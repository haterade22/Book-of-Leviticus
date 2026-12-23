--[[mudlet
type: script
name: Gear Audit
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Gear System
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- Gear Audit System for Achaea
-- Automates GEAR LIST ALL + GEAR PROBE to collect Set, Slot, and Effects
-- Usage: gearaudit [start|stop|show|set <name>|slot <slot>|effect <keyword>|bis|cat|scrap [set] [go] [tagged]|restore [go]|save|load|help]

--------------------------------------------------------------------------------
-- NAMESPACE AND CONFIGURATION
--------------------------------------------------------------------------------

gearAudit = gearAudit or {}

-- A RELOAD IN THE MIDDLE OF AN AUDIT (2026-12-15). The old copy's trigger on every line and its timers
-- are known only by the ids in the old state. Without this they lived on, the next audit read each line
-- twice, closed each probe at its first rule, and saved 48 pieces with no effects as a complete audit.
local cutShort = gearAudit.state ~= nil and gearAudit.state.phase ~= nil and gearAudit.state.phase ~= "IDLE"
local cutJob = cutShort and gearAudit.state.job or nil -- a scrap or a restore: it says what stands, at the end of this file
if gearAudit.state and gearAudit.cleanup then pcall(gearAudit.cleanup) end

-- What a running audit carries. Everything it reads goes into `staged`; `gearAudit.data` (and the
-- file) is replaced only when the audit ends with gear in hand (gearAudit.complete).
local function freshState()
  return {
    phase = "IDLE",           -- IDLE, LISTING, PROBING, COMPLETE
    triggers = {},            -- Store trigger IDs for cleanup
    timers = {},              -- Store timer IDs for cleanup
    probeQueue = {},          -- Queue of gear IDs to probe
    currentProbeIndex = 0,
    onList = nil,             -- what to do with the list once it is read
    job = nil,                -- the scrap or the restore that asked for it: { onFail = function(why) }
    known = nil,              -- the gear that the list is compared with (nil = gearAudit.data)
    ephemera = nil,           -- the last line of the list: held, and the most that we can hold
    ephemeraCap = nil,
    listingComplete = false,
    inList = false,           -- between the list's header and its last line
    paging = false,           -- a page ended with [Type MORE, and no row has come since
    staged = {},              -- the new audit, keyed by gear ID
    unread = {},              -- list lines that hold a piece and did not parse
    heldUnread = {},          -- the same, not yet known to belong to the list
    pending = nil,            -- the last line since the prompt that is no row; a row after it makes it a heading
    groupMark = nil,          -- the heading that the rows stand under: a tag of the player's own
    junkMark = nil,           -- true below the game's heading of the junk tag
    probe = nil,              -- the GEAR PROBE answer being read
    looked = nil,             -- probes of unread rows, for display only
    misses = {},              -- gear IDs with no probe answer that we can trust
    missRun = 0,
  }
end

gearAudit.state = freshState()

gearAudit.data = gearAudit.data or {} -- Main storage: keyed by gear ID. A reload keeps it
gearAudit.audit = nil       -- what THIS session's audit was worth ({complete=, misses=}); never saved

gearAudit.config = {
  probeDelay = 0.7,         -- Delay between probes (seconds)
  saveFile = "gearaudit",   -- Save file name
  listTimeout = 60,         -- seconds for GEAR LIST ALL to end
  listSettle = 1.5,         -- seconds after its last line, in which another list may still come
  probeTimeout = 10,        -- seconds for one GEAR PROBE to be answered
  maxMisses = 3,            -- that many probes in a row with no good answer stop the audit
  junkBatch = 20,           -- gear IDs in one GEAR JUNK command
  bisWeights = {
    addDmgPct       = 10.0,  -- +X% damage (best PvE stat)
    bonusDmgPct     = 10.0,  -- "attacks deal X% bonus damage" - same thing as addDmgPct
    celerity         = 8.0,  -- attack speed
    burstEffective   = 7.0,  -- burst dmg normalized to per-attack value
    ignorePct        = 6.0,  -- ignore denizen resistance
    critChancePct    = 5.0,  -- more crits = more damage, below flat damage%
    critDmgPct       = 4.0,  -- only pays on the crit fraction
    hpPct            = 3.0,  -- HP increase
    brDmgPct         = 3.0,  -- battlerage-only damage, a fraction of rounds
    hpRegenPct       = 2.5,  -- HP regen
    dmgReductionPct  = 2.0,  -- damage reduction
    rageGenPct       = 2.0,  -- enables battlerage, deals no damage itself
    brRageGenPct     = 2.0,  -- rage from battlerage abilities
    bleedDmgPct      = 2.0,  -- conditional on sustaining bleed
    -- BATTLERAGE COOLDOWN (v4.7.226). Was scored at ZERO -- no pattern for it existed
    -- anywhere in this file, so every "your battlerage abilities will cool down X% faster"
    -- piece ranked below a +1% crit trinket and fell straight into the scrap list. Rated just
    -- above rage generation: rage only ENABLES a battlerage, whereas the cooldown gates how
    -- often one can be used at all, and the Semiro log shows both binding in the same fight
    -- ("You must wait a short time before you can use a battlerage ability again." alongside
    -- "you lack the necessary Rage").
    brCooldownPct    = 2.5,
    -- Crit-on-strike DoT: also previously unscored. A fraction of crit damage, which is
    -- itself a fraction of hits, so it sits below flat crit damage.
    critDotPct       = 1.5,
    -- Mana regen was the last unscored family in the Mnemosyne set (~11 head pieces at zero).
    -- Below HP regen because HP is what actually binds when bashing -- but not dismissed:
    -- running out of mana IS a kill condition for some classes (Psion excise, the Kai Choke
    -- 250-mana floor), so a head that only offers mana is still worth more than nothing.
    manaRegenPct     = 1.5,
    resistPct        = 1.5,  -- resistance
    wpRegenPct       = 1.0,  -- WP regen
    blackoutPct      = 1.0,  -- blackout reduction
    -- THE FAMILIES OF 2026-12-21 (kb/raw/live/2026-12-21_gear_junk_restore.txt). Until then they gave no points.
    berserkPct       = 10.0, -- "deal 6% bonus damage, but you also take 6% increased damage": plain bonus damage ...
    berserkTakenPct  = 2.0,  -- ... less the damage taken, at the weight of the same % of damage reduction
    lowHealthDmgPct  = 1.0,  -- "when below thirty percent max health": we heal or leave then, so a tenth of flat damage
    healOnKillPct    = 2.0,  -- a share of max health, once for each kill: below a max health that is always there
    staggerPct       = 1.0,  -- the damage comes later and is not less: half of damage reduction
    entanglePct      = 1.0,  -- one affliction of a denizen avoided, now and then: like a shorter blackout
    enduranceRegenPct = 1.0, -- the same as willpower regeneration
    weaknessPct      = 0.5,  -- a few % for each hit taken, at most once in 20 s
    lokiPct          = 0.5,  -- shows what a hidden affliction was; cures nothing
    respawnFastPct   = 0.5,  -- no help in a fight; more kills an hour in one area
    respawnSlowPct   = 0.25, -- keeps a cleared way clear; nothing while hunting
    conditionalMult  = 0.5,  -- location-locked gear discounted 50%
    brMult           = 0.7,  -- battlerage-conditional discounted 30%
  },
  -- Table rendering. Columns auto-size to content; the Effects column takes whatever
  -- width is left and wraps rather than truncating.
  display = {
    width      = nil,   -- nil = auto-detect console columns; set a number to pin it
    maxWidth   = 200,   -- clamp for very wide consoles
    fallback   = 120,   -- used when getColumnCount() is unavailable
    minEffects = 40,    -- Effects column never narrower than this
  },
  -- Of each set, in each slot, for each CATEGORY, this many stay; the others are scrap (the maintainer, 2026-12-21:
  -- "only keep 1 per set per category that is the best"). Not saved to disk: a load of the script sets it again.
  keepPerSet = 1,
  scrapShare = 2 / 3,         -- GEAR CLEANUP JUNK: worth = the months left x 2/3, rounded down (3 of 3 rows, 2026-12-21)
  answerTimeout = 10,         -- seconds for GEAR CLEANUP JUNK to answer
  restoreWait = 4,            -- seconds after a GEAR RESTORE before the balance is looked at (it takes 3.5 s of balance)
  balanceTimeout = 20,        -- seconds for balance and equilibrium to come back
  maxRestores = 3,            -- the game restores a piece three times at most
}

--------------------------------------------------------------------------------
-- UTILITY FUNCTIONS
--------------------------------------------------------------------------------

function gearAudit.echo(text)
  if leviEcho then leviEcho("gear", text) else cecho("\n(LEVI): [gear] " .. text) end
end

--------------------------------------------------------------------------------
-- TABLE RENDERING HELPERS
--------------------------------------------------------------------------------

-- Usable console width in characters. getColumnCount() is not present in every
-- Mudlet build (and not in the test mock), so it is pcall-guarded.
function gearAudit.consoleWidth()
  local d = gearAudit.config.display
  if d.width then return d.width end

  local ok, cols = pcall(getColumnCount)
  if ok and type(cols) == "number" and cols > 40 then
    return math.min(cols - 2, d.maxWidth)
  end
  return d.fallback
end

-- Wrap text to `width` columns on word boundaries. Words longer than the column are
-- hard-split rather than overflowing the border. Always returns at least one line.
function gearAudit.wrapText(text, width)
  text = tostring(text or "")
  width = math.max(1, tonumber(width) or 1)

  local lines = {}
  local line = ""

  local function flush()
    table.insert(lines, line)
    line = ""
  end

  for word in text:gmatch("%S+") do
    -- Hard-split anything that can never fit on a line of its own
    while #word > width do
      if line ~= "" then flush() end
      table.insert(lines, word:sub(1, width))
      word = word:sub(width + 1)
    end

    if line == "" then
      line = word
    elseif #line + 1 + #word <= width then
      line = line .. " " .. word
    else
      flush()
      line = word
    end
  end

  if line ~= "" or #lines == 0 then flush() end
  return lines
end

-- ---------------------------------------------------------------------------
-- THE LOOK OF EVERY VIEW (the maintainer, 2026-12-17: "updated and made cleaner for the human eye")
-- ---------------------------------------------------------------------------
-- One layout for all views: a headline line (`leviEcho`, tag gear), a grey rule, a grey header row,
-- white rows with the numbers right-aligned, and a footer with the legend and the next commands.
-- Colours are the text roles of the style manual (section 5): a label, a quiet word or a header is
-- grey, a value is white, a command is cyan, a worn piece and the best piece are green, and a `?` that
-- says "the game's own words, no short form yet" is gold (OPEN). No colour per column.
-- The details, and the rules that a test holds: .claude/projects/gear-audit/README.md, "How the display reads".
local VIEW_MAX = 110 -- the style manual: one line under 110 characters, so that it fits one row

-- The width of a view: the console, but never over VIEW_MAX.
function gearAudit.viewWidth()
  return math.max(60, math.min(gearAudit.consoleWidth(), VIEW_MAX))
end

local function padR(s, w) s = tostring(s); return s .. string.rep(" ", w - #s) end
local function padL(s, w) s = tostring(s); return string.rep(" ", w - #s) .. s end
-- A word of the player that goes into an echo: a "<" would start a colour tag.
-- `max` caps the length with "..." (a headline must stay in one row whatever the player typed).
local function safe(s, max)
  s = tostring(s):gsub("<", "(")
  if max and #s > max then s = s:sub(1, max - 3) .. "..." end
  return s
end

-- {{text, colour}, ...} -> the cecho string and its plain length, so that a continuation row can be
-- indented exactly under the column that it continues.
local function build(parts)
  local out, n = {}, 0
  for _, p in ipairs(parts) do
    out[#out + 1] = "<" .. (p[2] or "white") .. ">" .. p[1]
    n = n + #p[1]
  end
  return table.concat(out), n
end

-- Sorted slot order for display
local SLOT_ORDER = {"head", "chest", "arms", "hands", "waist", "legs", "feet", "back", "neck", "ring", "trinket"}

local function sortedSlots(bySlot)
  local ordered = {}
  -- Add known slots in order
  for _, slot in ipairs(SLOT_ORDER) do
    if bySlot[slot] then table.insert(ordered, slot) end
  end
  -- Add any unknown slots at end
  for slot, _ in pairs(bySlot) do
    local found = false
    for _, s in ipairs(SLOT_ORDER) do
      if s == slot then found = true; break end
    end
    if not found then table.insert(ordered, slot) end
  end
  return ordered
end

local function rule()
  cecho("\n<grey>" .. string.rep("-", gearAudit.viewWidth()))
end

-- The last line of a view: what the marks mean (grey) and the commands that go on (cyan).
local function footer(legend, commands)
  local width = gearAudit.viewWidth()
  local line = ""
  for _, item in ipairs(legend or {}) do
    if line ~= "" and #line + 3 + #item > width then cecho("\n<grey>" .. line); line = "" end
    line = (line == "") and item or (line .. "   " .. item)
  end
  if line ~= "" then cecho("\n<grey>" .. line) end
  -- The commands, wrapped like the legend; the first line starts with "Next:".
  local parts, plain, first = {}, "Next:", true
  local function flush()
    if #parts == 0 then return end
    cecho("\n<grey>" .. (first and "Next: " or "      ") .. table.concat(parts, "   "))
    parts, plain, first = {}, "      ", false
  end
  for _, c in ipairs(commands or {}) do
    if #parts > 0 and #plain + 3 + #c > width then flush() end
    parts[#parts + 1] = "<cyan>" .. c .. "<grey>"
    plain = plain .. "   " .. c
  end
  flush()
  cecho("\n")
end

-- Three-letter word of a rarity. The word is shown, the colour is not: dark_violet (rare) is 2.4:1 on black.
local RARITY_CODE = { common = "cmn", uncommon = "unc", rare = "rare", epic = "epic", legendary = "leg",
  mythic = "myth", remnant = "rem" }
local function rarityCode(rarity)
  return RARITY_CODE[rarity or ""] or (rarity and tostring(rarity)) or "?"
end
local function rarityColour(code) return code == "cmn" and "grey" or "white" end

-- The short form of a piece's effect, for a row. Returns text, raw. raw = true: no short form exists,
-- the text is the game's own words IN FULL (or, with no probe, the list's phrase), and the row says so
-- with a gold `?`. A short form is never cut: `gearaudit detail <id>` shows the sentences themselves.
function gearAudit.briefEffect(gear)
  local effects = gear.effects
  if not effects or #effects == 0 then
    if gear.listEffect and gear.listEffect ~= "" then return gear.listEffect .. " (list only)", true end
    return "(no effect recorded)", true
  end
  local s = gearAudit.summarizeEffect(effects)
  if s == table.concat(effects, " ") then return s, true end
  -- The stored-battlerage clause that summarizeEffect appends repeats the "w/BR" tag that its own
  -- pattern already put on the figure: "Celerity +1 w/BR, w/BR: increases your celerity by 1".
  local head, cond = s:match("^(.*), w/BR: [^()]*( %b())$")
  if not head then head, cond = s:match("^(.*), w/BR: [^()]*$"), "" end
  if head and head:find("w/BR", 1, true) then s = head .. cond end
  return s, false
end

-- The score for a column: a piece whose effect gives no points that we can read shows `-`, not 0.0.
local function scoreText(gear, score)
  if score == 0 and #gearAudit.unreadEffects(gear) > 0 then return "-" end
  return string.format("%.1f", score)
end

-- One effect, wrapped under its column. `lead` is the coloured start of the row and `leadLen` its plain
-- length; a raw effect gets the gold `?` in the two characters before the text.
local function effectRows(lead, leadLen, effect, raw)
  local effW = math.max(gearAudit.viewWidth() - leadLen - 2, gearAudit.config.display.minEffects)
  local lines = gearAudit.wrapText(effect, effW)
  cecho("\n" .. lead .. (raw and "<gold>?<white> " or "<white>  ") .. lines[1])
  for i = 2, #lines do
    cecho("\n" .. string.rep(" ", leadLen + 2) .. "<white>" .. lines[i])
  end
end

function gearAudit.status()
  local st = gearAudit.state
  gearAudit.echo("STATUS -- phase <white>" .. st.phase .. "<NavajoWhite>, <white>" .. gearAudit.tableSize(gearAudit.data)
    .. "<NavajoWhite> pieces, probe <white>" .. st.currentProbeIndex .. "<NavajoWhite> of <white>" .. #st.probeQueue)
end

--------------------------------------------------------------------------------
-- INITIALIZATION AND CLEANUP
--------------------------------------------------------------------------------

function gearAudit.init()
  gearAudit.state = freshState()
end

function gearAudit.cleanup()
  -- Kill all triggers
  for _, trigId in ipairs(gearAudit.state.triggers) do
    if killTrigger then killTrigger(trigId) end
  end
  -- Kill all timers
  for _, timerId in ipairs(gearAudit.state.timers) do
    if killTimer then killTimer(timerId) end
  end
  gearAudit.state.triggers = {}
  gearAudit.state.timers = {}
end

-- Text of the GAME, word for word: echo, so that a "<word>" in it is no colour.
local function showRaw(lines)
  for _, ln in ipairs(lines) do echo("\n  " .. ln) end
  echo("\n")
end

-- An audit that cannot finish changes NOTHING (2026-12-15). Until then `start` cleared the data
-- first, and a stop, a timeout, a disconnect or a list with no readable row wrote what little there
-- was over the file AND over the profile backup: after the game's new list, an empty table.
-- `offline`: the connection is gone, so nothing can be sent.
function gearAudit.fail(why, offline)
  gearAudit.cleanup()
  gearAudit.state.phase = "IDLE"
  local job = gearAudit.state.job
  if job then return job.onFail(why, offline) end -- `gearaudit scrap` and `gearaudit restore` say what stands
  gearAudit.echo("<indian_red>Audit stopped<NavajoWhite>: " .. why .. " Nothing is replaced: the audit from before stays ("
    .. gearAudit.tableSize(gearAudit.data) .. " items).")
end

--------------------------------------------------------------------------------
-- PERSISTENCE
--------------------------------------------------------------------------------

function gearAudit.save()
  if not next(gearAudit.data) then
    gearAudit.echo("No gear to save. The saved audit stays as it is.")
    return
  end
  local separator = package.config:sub(1, 1)
  local filepath = getMudletHomeDir() .. separator .. gearAudit.config.saveFile
  table.save(filepath, gearAudit.data)

  -- Profile backup (re-read from file to avoid circular ref issues). A file that reads back empty
  -- leaves the backup as it was.
  local into = {}
  local ok = pcall(table.load, filepath, into)
  if ok and next(into) then
    _ataxia_backup = _ataxia_backup or {}
    _ataxia_backup.gearaudit = into
  end

  gearAudit.echo("Saved " .. gearAudit.tableSize(gearAudit.data) .. " gear items to disk.")
end

-- A run compares the game with gearAudit.data, so nothing may change that table under it.
local function whileRunning()
  if gearAudit.state.phase == "IDLE" then return false end
  gearAudit.echo("Not now: an audit, a scrap or a restore is running. Try again when it is done, or type <cyan>gearaudit stop<NavajoWhite>.")
  return true
end

function gearAudit.load()
  if whileRunning() then return end
  local separator = package.config:sub(1, 1)
  local filepath = getMudletHomeDir() .. separator .. gearAudit.config.saveFile
  local into = {}
  -- A file that does not load raises: then the profile backup, as for an empty one.
  if io.exists(filepath) and not pcall(table.load, filepath, into) then into = {} end
  gearAudit.audit = nil -- old data: `gearaudit scrap` wants an audit of this session
  if next(into) then
    gearAudit.data = into
    gearAudit.echo("Loaded " .. gearAudit.tableSize(gearAudit.data) .. " gear items from disk.")
  elseif _ataxia_backup and _ataxia_backup.gearaudit and next(_ataxia_backup.gearaudit) then
    gearAudit.data = deepcopy(_ataxia_backup.gearaudit)
    gearAudit.echo("Loaded " .. gearAudit.tableSize(gearAudit.data) .. " gear items from profile backup.")
  else
    gearAudit.echo("No saved gear audit data found.")
  end
end

function gearAudit.tableSize(t)
  local count = 0
  for _ in pairs(t) do count = count + 1 end
  return count
end

--------------------------------------------------------------------------------
-- EFFECT SUMMARIZER - Parse effect text into concise summary
--------------------------------------------------------------------------------

function gearAudit.summarizeEffect(effects)
  if not effects or #effects == 0 then return "" end

  -- Combine all effect lines into one string for parsing
  local fullText = table.concat(effects, " ")
  local summary = {}

  -- Check for location/condition requirements
  local condition = ""
  if fullText:find("requires you to be in Annwyn") then
    condition = " (Annwyn)"
  elseif fullText:find("requires you to be in the Underworld") then
    condition = " (Underworld)"
  elseif fullText:find("requires you to be within an underground") then
    condition = " (Underground)"
  elseif fullText:find("requires you to be within a watery") then
    condition = " (Water)"
  elseif fullText:find("requires you to be within a forest") then
    condition = " (Forest)"
  elseif fullText:find("only active in woodland environments", 1, true) then
    condition = " (Woodland)"
  elseif fullText:find("requires you to be on the Bjarndyr Plane", 1, true) then
    condition = " (Bjarndyr or Yggdrasil)"
  elseif fullText:find("be on one of the Elemental Planes", 1, true) then
    condition = " (Elemental Planes)"
  elseif fullText:find("requires you to be in the (%w+) environment") then -- celerity boots, probed 2026-12-15
    local place = fullText:match("requires you to be in the (%w+) environment")
    condition = " (" .. place:sub(1, 1):upper() .. place:sub(2) .. ")"
  elseif fullText:find("battlerage") and fullText:find("requires") then
    condition = " (Battlerage)"
  end

  -- Damage Reduction: "Reduces your physical damage taken by X%"
  local dmgType, dmgPct = fullText:match("[Rr]educes your (%w+) damage taken by (%d+)%%")
  if dmgType and dmgPct then
    table.insert(summary, "-" .. dmgPct .. "% " .. dmgType:sub(1,1):upper() .. dmgType:sub(2) .. " Dmg")
  end

  -- Resistance: "You gain X% resistance against Y"
  local resPct, resType = fullText:match("gain (%d+)%% resistance against (.-)%.")
  if resPct and resType then
    -- Shorten the resistance type
    resType = resType:gsub(" sourced damage", ""):gsub(" damage", ""):gsub("all ", "")
    resType = resType:gsub("physical", "Phys"):gsub("magical", "Magic"):gsub("asphyxiation", "Asphyx")
    table.insert(summary, "+" .. resPct .. "% vs " .. resType)
  end

  -- Celerity: "increases your celerity by X"
  local celVal = fullText:match("increases your celerity by (%d+)")
  if celVal then
    local celCondition = ""
    if fullText:find("stored battlerage") then celCondition = " w/BR" end
    table.insert(summary, "Celerity +" .. celVal .. celCondition)
  end

  -- Additional damage percent: "deal an additional X% damage"
  local addDmgPct = fullText:match("deal an additional (%d+)%% damage")
  if addDmgPct then
    local race = fullText:match("against those of the (.-) race")
    local as = fullText:match("%% damage as ([%a ]+)%.")
    table.insert(summary, "+" .. addDmgPct .. "% Dmg" .. (race and (" vs " .. race) or as and (" as " .. as) or ""))
  end

  -- The families of 2026-12-21
  local berserk, taken = fullText:match("against denizens deal (%d+)%% bonus damage, but you also take (%d+)%% increased damage")
  if berserk then table.insert(summary, "+" .. berserk .. "% Dmg, +" .. taken .. "% damage taken") end
  local lowHealth = fullText:match("below thirty percent max health, you will deal (%d+)%% more damage")
  if lowHealth then table.insert(summary, "+" .. lowHealth .. "% Dmg below 30% health") end
  local onKill = fullText:match("slay a denizen, you will heal for (%d+)%% of your maximum health")
  if onKill then table.insert(summary, "Heal " .. onKill .. "% on a kill") end
  local stagger = fullText:match("(%d+)%% of upfront damage taken will instead be taken over time")
  if stagger then table.insert(summary, "Stagger " .. stagger .. "% of damage taken") end
  local loki = fullText:match("loki venom from a denizen, you have an? (%d+)%% chance for the affliction to not be hidden")
  if loki then table.insert(summary, loki .. "% to see a loki affliction") end

  -- Additional damage type: "deal an additional blunt damage"
  local addDmgType = fullText:match("deal an additional (%w+) damage")
  if addDmgType and not addDmgPct then
    table.insert(summary, "+" .. addDmgType:sub(1,1):upper() .. addDmgType:sub(2) .. " Dmg")
  end

  -- Ignore resistance: "ignore X% of a denizen's Y resistance"
  -- Non-greedy: effects are concatenated, so (.+) would swallow every following sentence.
  local ignorePct, ignoreType = fullText:match("ignore (%d+)%% of a denizen's (.-) resistance")
  if ignorePct and ignoreType then
    ignoreType = ignoreType:gsub("physical ", "Phys "):gsub("magical ", "Magic ")
    table.insert(summary, "Ignore " .. ignorePct .. "% " .. ignoreType)
  end

  -- Blackout reduction: "Blackout from denizens will be X% shorter"
  local blackoutPct = fullText:match("[Bb]lackout.-will be (%d+)%% shorter")
  if blackoutPct then
    table.insert(summary, "-" .. blackoutPct .. "% Blackout")
  end

  -- Chance effect: "you have a X% chance"
  local chancePct, chanceEffect = fullText:match("you have a (%d+)%% chance to (.-)%.")
  if chancePct and chanceEffect then
    chanceEffect = chanceEffect:gsub("recover ", "Recover ")
    table.insert(summary, chancePct .. "% " .. chanceEffect)
  end

  -- Health regen: "health regeneration is increased" or "health will regenerate X% faster"
  local regenPct = fullText:match("health will regenerate (%d+)%% faster")
  if regenPct then
    local regenCond = ""
    if fullText:find("stored battlerage") then regenCond = " w/BR" end
    table.insert(summary, "+" .. regenPct .. "% HP Regen" .. regenCond)
  elseif fullText:find("health regeneration is increased") then
    regenPct = fullText:match("increased by (%d+)%%")
    if regenPct then
      table.insert(summary, "+" .. regenPct .. "% HP Regen")
    else
      table.insert(summary, "+HP Regen")
    end
  end

  -- Willpower regen: "your willpower will regenerate X% faster"
  local wpRegenPct = fullText:match("willpower will regenerate (%d+)%% faster")
  if wpRegenPct then
    local wpCond = ""
    if fullText:find("stored battlerage") then wpCond = " w/BR" end
    table.insert(summary, "+" .. wpRegenPct .. "% WP Regen" .. wpCond)
  end

  -- Health increased: "your health is increased by X%"
  local hpIncrease = fullText:match("health is increased by (%d+)%%")
  if hpIncrease then
    local hpCond = ""
    if fullText:find("suffused with battlerage") then hpCond = " w/BR" end
    table.insert(summary, "+" .. hpIncrease .. "% HP" .. hpCond)
  end

  -- Burst damage: "additional burst of X% Y damage" or "additional burst of X% Y Z damage"
  -- Try two-word type first (e.g., "physical cutting"), then single-word (e.g., "magical")
  local burstPct, burstType = fullText:match("additional burst of (%d+)%% (%w+ %w+) damage")
  if not burstPct then
    burstPct, burstType = fullText:match("additional burst of (%d+)%% (%w+) damage")
  end
  if burstPct and burstType then
    burstType = burstType:gsub("physical ", "Phys "):gsub("magical", "Magic"):gsub("physical", "Phys")
    local cdText = ""
    local cooldown = fullText:match("(%d+) second cooldown")
    if cooldown then cdText = " (" .. cooldown .. "s CD)" end
    table.insert(summary, "+" .. burstPct .. "% " .. burstType .. " Burst" .. cdText)
  end

  -- Endurance/willpower recovery
  local endWillPct = fullText:match("(%d+)%% chance to recover endurance")
  if endWillPct then
    table.insert(summary, endWillPct .. "% Endurance Recov")
  end
  local willPct = fullText:match("(%d+)%% chance to recover willpower")
  if willPct then
    table.insert(summary, willPct .. "% Willpower Recov")
  end

  -- Afflict chance: "X% chance to afflict them with Y"
  local afflictPct, afflictType = fullText:match("(%d+)%% chance to afflict them with (%w+)")
  -- Not when the chance clause above has said it already: its "afflict them with the weakness
  -- affliction" would print again as "2% the" (the live piece 1273, 2026-12-17).
  if afflictPct and afflictType and not (chanceEffect and chanceEffect:find("^afflict")) then
    table.insert(summary, afflictPct .. "% " .. afflictType)
  end

  -- Bonus damage: "Your attacks will deal X% bonus damage ..."
  local bonusDmg = fullText:match("attacks will deal (%d+)%% bonus")
  if bonusDmg then
    table.insert(summary, "+" .. bonusDmg .. "% Bonus Dmg")
  end

  -- Rage generation. The "less" form must be tested FIRST or the generic
  -- "generate (%d+)%%" below would label a penalty as a bonus.
  local rageLess = fullText:match("generate (%d+)%% less")
  if rageLess then
    table.insert(summary, "-" .. rageLess .. "% Rage Gen")
  else
    local rageGen = fullText:match("attacks will generate (%d+)%%")
    if rageGen then
      table.insert(summary, "+" .. rageGen .. "% Rage Gen")
    end
  end

  -- Battlerage ability modifiers
  local brDmg = fullText:match("battlerage abilities will deal (%d+)%%")
  if brDmg then
    table.insert(summary, "+" .. brDmg .. "% BR Dmg")
  end
  local brRage = fullText:match("battlerage abilities will generate (%d+)%%")
  if brRage then
    table.insert(summary, "+" .. brRage .. "% BR Rage")
  end

  -- Critical hits
  local critDmg = fullText:match("[Ii]ncreases the damage of your critical.-(%d+)%%")
  if critDmg then
    table.insert(summary, "+" .. critDmg .. "% Crit Dmg")
  end
  local critChance = fullText:match("[Ii]ncreases your chance to deal.-(%d+)%%")
  if critChance then
    table.insert(summary, "+" .. critChance .. "% Crit Chance")
  end
  -- The captured clause continues the game's own sentence, so the percent stays in
  -- front of it: "Crit: 16% of the damage dealt is returned ..."
  -- COMPACT, not a sentence fragment (v4.7.226). These three used to splice the game's own
  -- clause onto a label, producing "Bleed: a denizen, you will automatically clot 18% of it" --
  -- ungrammatical, and long enough to force every such row to wrap onto two lines in the audit
  -- table. The column exists to be SCANNED; the full text is a `gearaudit detail <id>` away.
  -- The on-crit clause is NOT always a DoT -- lifesteal ("returned as health") uses the same
  -- opener, and an existing test proves it. So the effect is TAGGED from its own wording
  -- rather than assumed; anything unrecognised keeps a clipped version of the real clause,
  -- which is still shorter than the whole sentence but never claims something false.
  local onCritPct, onCritClause = fullText:match("[Ww]hen you critically strike, (%d+)%%%s*(.-)%.")
  if onCritPct then
    local tag
    if not onCritClause or onCritClause == "" then
      tag = nil
    elseif onCritClause:find("DoT") or onCritClause:find("over the next") then
      tag = "as DoT"
    elseif onCritClause:find("returned as health") then
      tag = "as health"
    elseif #onCritClause > 22 then
      tag = onCritClause:sub(1, 21) .. "."
    else
      tag = onCritClause
    end
    table.insert(summary, "Crit: " .. onCritPct .. "%" .. (tag and (" " .. tag) or ""))
  end
  local brCdPct = fullText:match("battlerage abilities will cool down (%d+)%%")
  if brCdPct then
    -- Was not summarised AT ALL, so the whole two-sentence effect printed verbatim -- the
    -- single biggest cause of wrapping in the table, across ~20 chest pieces.
    local where = fullText:find("within the waters of the Mnemosyne") and " (Mnem)" or ""
    table.insert(summary, "BR cooldown -" .. brCdPct .. "%" .. where)
  end

  -- Stored-battlerage clause: "While you have any amount of stored battlerage, X."
  local storedBR = fullText:match("[Ww]hile you have any amount of stored battlerage,%s*(.-)%.")
  if storedBR then
    table.insert(summary, "w/BR: " .. storedBR)
  end

  -- Bleed synergy: "When sustaining bleeding from X, ..."
  local clotPct = fullText:match("[Ww]hen sustaining bleeding from.-automatically clot (%d+)%%")
  if clotPct then
    table.insert(summary, "Auto-clot " .. clotPct .. "%")
  else
    local bleed = fullText:match("[Ww]hen sustaining bleeding from%s*(.-)%.")
    if bleed then table.insert(summary, "Bleed: " .. bleed) end
  end

  -- Experience loss reduction
  local xpLoss = fullText:match("lose (%d+)%% less experience")
  if xpLoss then
    table.insert(summary, "-" .. xpLoss .. "% XP Loss")
  end

  -- "Provides a X% chance to Y."
  local providesPct, providesEffect = fullText:match("[Pp]rovides a (%d+)%% chance to (.-)%.")
  if providesPct and providesEffect then
    table.insert(summary, providesPct .. "% " .. providesEffect)
  end

  -- Execute-style: "When striking a denizen below X, ..."
  local execPct = fullText:match("[Ww]hen striking a denizen below.-(%d+)%% bonus")
  if execPct then
    table.insert(summary, "Execute +" .. execPct .. "%")
  else
    local execute = fullText:match("[Ww]hen striking a denizen below%s*(.-)%.")
    if execute then table.insert(summary, "Execute: " .. execute) end
  end

  -- Respawn modifier: "Denizens you slay will respawn X."
  local respawn = fullText:match("[Dd]enizens you slay will respawn%s*(.-)%.")
  if respawn then
    table.insert(summary, "Respawn: " .. respawn)
  end

  -- No pattern matched: show the raw effect text IN FULL. The display wraps rather
  -- than truncates, so an unrecognised effect stays readable (and its wording is what
  -- a new pattern gets written from).
  if #summary == 0 then
    return table.concat(effects, " ")
  end

  return table.concat(summary, ", ") .. condition
end

--------------------------------------------------------------------------------
-- BiS SCORING ENGINE - Extract numeric stats and score for PvE
--------------------------------------------------------------------------------

-- Extract structured numeric data from raw effects array
function gearAudit.scoreEffect(effects)
  if not effects or #effects == 0 then return {} end

  local fullText = table.concat(effects, " ")
  local scored = {}

  -- Detect condition
  if fullText:find("requires you to be in Annwyn") then
    scored.condition = "Annwyn"; scored.conditional = true
  elseif fullText:find("requires you to be in the Underworld") then
    scored.condition = "Underworld"; scored.conditional = true
  elseif fullText:find("requires you to be within an underground") then
    scored.condition = "Underground"; scored.conditional = true
  elseif fullText:find("requires you to be within a watery") then
    scored.condition = "Water"; scored.conditional = true
  elseif fullText:find("requires you to be within a forest") then
    scored.condition = "Forest"; scored.conditional = true
  elseif fullText:find("within the waters of the Mnemosyne") then
    -- NAMED but NOT discounted (v4.7.226). Every other condition here is a place we pass
    -- through; the Mnemosyne is where this character does essentially all of their bashing, so
    -- applying `conditionalMult` would under-rate the gear precisely where it is worn. It is
    -- still recorded, so `gearaudit score` shows the restriction and anyone bashing elsewhere
    -- can see at a glance why the piece is dead weight for them.
    scored.condition = "Mnemosyne"
  elseif fullText:find("only active in woodland environments", 1, true) then
    scored.condition = "Woodland"; scored.conditional = true
  elseif fullText:find("requires you to be on the Bjarndyr Plane", 1, true) then
    scored.condition = "Bjarndyr or Yggdrasil"; scored.conditional = true
  elseif fullText:find("be on one of the Elemental Planes", 1, true) then
    scored.condition = "Elemental Planes"; scored.conditional = true
  elseif fullText:find("requires you to be in the (%w+) environment") then
    scored.condition = fullText:match("requires you to be in the (%w+) environment"); scored.conditional = true
  end
  if fullText:find("battlerage") and fullText:find("requires") then
    scored.brCondition = true; scored.conditional = true
  end

  -- Additional damage %
  local addDmg = fullText:match("deal an additional (%d+)%% damage")
  if addDmg then scored.addDmgPct = tonumber(addDmg) end

  -- Celerity
  local cel = fullText:match("increases your celerity by (%d+)")
  if cel then scored.celerity = tonumber(cel) end

  -- Burst damage + cooldown
  local burstPct = fullText:match("additional burst of (%d+)%%")
  if burstPct then
    scored.burstPct = tonumber(burstPct)
    local cd = fullText:match("(%d+) second cooldown")
    scored.burstCooldown = cd and tonumber(cd) or 30  -- default 30s if not stated
  end

  -- Ignore denizen resistance
  local ignorePct = fullText:match("ignore (%d+)%% of a denizen")
  if ignorePct then scored.ignorePct = tonumber(ignorePct) end

  -- HP increase
  local hpPct = fullText:match("health is increased by (%d+)%%")
  if hpPct then scored.hpPct = tonumber(hpPct) end

  -- HP regen
  local hpRegen = fullText:match("health will regenerate (%d+)%% faster")
  if not hpRegen then
    hpRegen = fullText:match("health regeneration is increased by (%d+)%%")
  end
  if hpRegen then scored.hpRegenPct = tonumber(hpRegen) end

  -- WP regen
  local manaRegen = fullText:match("mana will regenerate (%d+)%% faster")
  if manaRegen then scored.manaRegenPct = tonumber(manaRegen) end
  local wpRegen = fullText:match("willpower will regenerate (%d+)%% faster")
  if wpRegen then scored.wpRegenPct = tonumber(wpRegen) end

  -- Damage reduction
  local dmgRedPct = fullText:match("[Rr]educes your %w+ damage taken by (%d+)%%")
  if dmgRedPct then scored.dmgReductionPct = tonumber(dmgRedPct) end

  -- Resistance
  local resPct = fullText:match("gain (%d+)%% resistance")
  if resPct then scored.resistPct = tonumber(resPct) end

  -- Blackout reduction
  local blackout = fullText:match("[Bb]lackout.-will be (%d+)%% shorter")
  if blackout then scored.blackoutPct = tonumber(blackout) end

  -- Bonus damage ("attacks will deal X% bonus damage")
  local bonusDmg = fullText:match("attacks will deal (%d+)%% bonus")
  if bonusDmg then scored.bonusDmgPct = tonumber(bonusDmg) end

  -- Rage generation. "less" first, or the penalty scores as a bonus.
  local rageLess = fullText:match("generate (%d+)%% less")
  if rageLess then
    scored.rageGenPct = -tonumber(rageLess)
  else
    local rageGen = fullText:match("attacks will generate (%d+)%%")
    if rageGen then scored.rageGenPct = tonumber(rageGen) end
  end

  -- Battlerage ability modifiers
  local brDmg = fullText:match("battlerage abilities will deal (%d+)%%")
  if brDmg then scored.brDmgPct = tonumber(brDmg) end
  local brRage = fullText:match("battlerage abilities will generate (%d+)%%")
  if brRage then scored.brRageGenPct = tonumber(brRage) end
  -- "Your battlerage abilities will cool down 21% faster." Previously unscored ENTIRELY --
  -- no pattern for it existed anywhere in this file.
  local brCd = fullText:match("battlerage abilities will cool down (%d+)%%")
  if brCd then scored.brCooldownPct = tonumber(brCd) end
  -- "When you critically strike, 17% of the damage will be dealt as an additional DoT..."
  -- The summariser recognised this shape; the scorer had no stat for it.
  local critDot = fullText:match("[Ww]hen you critically strike, (%d+)%%")
  if critDot then scored.critDotPct = tonumber(critDot) end

  -- Critical hits
  local critDmg = fullText:match("[Ii]ncreases the damage of your critical.-(%d+)%%")
  if critDmg then scored.critDmgPct = tonumber(critDmg) end
  local critChance = fullText:match("[Ii]ncreases your chance to deal.-(%d+)%%")
  if critChance then scored.critChancePct = tonumber(critChance) end

  -- Bleed synergy, only when it carries a number
  local bleedPct = fullText:match("[Ww]hen sustaining bleeding from.-(%d+)%%")
  if bleedPct then scored.bleedDmgPct = tonumber(bleedPct) end

  -- The families of 2026-12-21, each from the game's own sentence (gearAudit.config.bisWeights has the reasons)
  local function number(stat, pattern) scored[stat] = tonumber((fullText:match(pattern))) end
  local berserk, taken = fullText:match("against denizens deal (%d+)%% bonus damage, but you also take (%d+)%% increased damage")
  if berserk then scored.berserkPct, scored.berserkTakenPct = tonumber(berserk), -tonumber(taken) end
  number("lowHealthDmgPct", "below thirty percent max health, you will deal (%d+)%% more damage")
  number("healOnKillPct", "slay a denizen, you will heal for (%d+)%% of your maximum health")
  number("staggerPct", "(%d+)%% of upfront damage taken will instead be taken over time")
  number("entanglePct", "(%d+)%% chance to avoid becoming entangled by a denizen")
  number("enduranceRegenPct", "endurance will regenerate (%d+)%% faster")
  number("weaknessPct", "(%d+)%% chance to afflict them with the weakness affliction")
  number("lokiPct", "loki venom from a denizen, you have an? (%d+)%% chance for the affliction to not be hidden")
  number("respawnFastPct", "[Dd]enizens you slay will respawn (%d+)%% faster")
  number("respawnSlowPct", "[Dd]enizens you slay will respawn (%d+)%% more slowly")

  return scored
end

-- Score a PIECE: its effects, and the two limits that the game's list names for it (2026-12-15).
-- `constraint` is the list's own column ("moghedu underg", "desert"); the probe's sentence for most of
-- them has never been captured, so without this a desert-only piece scored as if it worked anywhere.
-- `denizenType` is the list's "[Undead]": that effect counts against one kind of denizen only.
-- The Mnemosyne is named and not discounted, as in scoreEffect.
function gearAudit.scoreGear(gear)
  local scored = gearAudit.scoreEffect((gearAudit.effectLines(gear.effects)))
  if not scored.condition then
    if gear.constraint == "mnemosyne" then
      scored.condition = "Mnemosyne"
    elseif gear.constraint then
      scored.condition, scored.conditional = gear.constraint, true
    end
  end
  if gear.denizenType then
    scored.condition = (scored.condition and scored.condition .. ", " or "") .. "vs " .. gear.denizenType
    scored.conditional = true
  end
  return scored
end

-- The lines of an effect that are the game's own sentences, and those that are not. A line of somebody
-- else between the rules of a probe ("Bob says, ...") must give no points. Every effect on file opens
-- with one of these words; a line that goes on from the one before it needs none.
local OPENERS = {}
for word in ("Your You When While Increases Decreases Reduces Causes Provides Grants Gain Blackout Denizens This If Each Every"):gmatch("%a+") do
  OPENERS[word] = true
end
function gearAudit.effectLines(effects)
  local good, bad, open = {}, {}, false
  for _, ln in ipairs(effects or {}) do
    if not ln:find('"', 1, true) and (open or OPENERS[ln:match("^%a+") or ""] or ln:find("^%d+%% of upfront damage taken ")) then
      good[#good + 1] = ln
      open = not ln:match("[%.!?]%s*$")
    else
      bad[#bad + 1] = ln
    end
  end
  return good, bad
end

-- Two pieces of EQUAL score: the higher rarity first (the game: "the higher rarity should always
-- outclass the lower"), then the one that lasts longer, then the ID, so that two runs agree.
-- Rarity gives no points: its better numbers are already in the effect.
local RARITY_RANK = { common = 1, rare = 2, remnant = 3 }
function gearAudit.tieBreak(a, b)
  local ra, rb = RARITY_RANK[a.rarity] or 0, RARITY_RANK[b.rarity] or 0
  if ra ~= rb then return ra > rb end
  local ma, mb = tonumber(a.monthsLeft) or 0, tonumber(b.monthsLeft) or 0
  if ma ~= mb then return ma > mb end
  return (tonumber(a.id) or 0) < (tonumber(b.id) or 0)
end

-- Calculate PvE score from scored effects
-- Returns: score (number), breakdown (table of {stat, value, weight, points})
function gearAudit.calculateScore(scored)
  local w = gearAudit.config.bisWeights
  local score = 0
  local breakdown = {}

  -- Determine conditional multiplier
  local mult = 1.0
  if scored.conditional then
    -- A place limit is the stronger one: "stored battlerage ... requires you to be within an underground
    -- environment" counts half, not the battlerage share (the real probes of celerity boots, 2026-12-15).
    local place = scored.condition and scored.condition ~= "Mnemosyne"
    mult = (scored.brCondition and not place) and w.brMult or w.conditionalMult
  end

  local function add(stat, key)
    local value, weight = scored[key], w[key]
    if not value or value == 0 then return end
    local pts = value * weight * mult
    score = score + pts
    table.insert(breakdown, {stat = stat, key = key, value = value, weight = weight, mult = mult, points = pts})
  end

  add("Additional Damage", "addDmgPct")
  add("Celerity", "celerity")

  -- Burst: normalize to per-attack effective value (3s combat cycle)
  if scored.burstPct and scored.burstPct > 0 then
    local cd = scored.burstCooldown or 30
    local effective = scored.burstPct / (cd / 3)
    local pts = effective * w.burstEffective * mult
    score = score + pts
    table.insert(breakdown, {
      stat = "Burst Damage", key = "burst", value = scored.burstPct, weight = w.burstEffective,
      mult = mult, points = pts, note = string.format("%.1f%% eff (%ds CD)", effective, cd)
    })
  end

  add("Ignore Resistance", "ignorePct")
  add("Bonus Damage", "bonusDmgPct")
  add("Crit Chance", "critChancePct")
  add("Crit Damage", "critDmgPct")
  add("HP Increase", "hpPct")
  add("Battlerage Damage", "brDmgPct")
  add("HP Regen", "hpRegenPct")
  add("Damage Reduction", "dmgReductionPct")
  add("Rage Generation", "rageGenPct")
  add("Battlerage Rage Gen", "brRageGenPct")
  add("Battlerage Cooldown", "brCooldownPct")
  add("Crit DoT", "critDotPct")
  add("Bleed Damage", "bleedDmgPct")
  add("Resistance", "resistPct")
  add("WP Regen", "wpRegenPct")
  add("Mana Regen", "manaRegenPct")
  add("Blackout Reduction", "blackoutPct")
  add("Berserker Damage", "berserkPct")
  add("Berserker Damage Taken", "berserkTakenPct")
  add("Low-Health Damage", "lowHealthDmgPct")
  add("Heal on Kill", "healOnKillPct")
  add("Stagger", "staggerPct")
  add("Entangle Avoidance", "entanglePct")
  add("Endurance Regen", "enduranceRegenPct")
  add("Weakness Chance", "weaknessPct")
  add("Loki Insight", "lokiPct")
  add("Faster Respawn", "respawnFastPct")
  add("Slower Respawn", "respawnSlowPct")

  return score, breakdown
end

-- ---------------------------------------------------------------------------
-- BEST IN SLOT *PER CATEGORY* (v4.7.226)
-- ---------------------------------------------------------------------------
-- User: "We must categorize them.. Best in Slot per category. Best damage, rage generation,
-- defensive stuff, etc per slot."
--
-- Exactly right, and the single-score BiS was hiding the real decision. One chest slot holds
-- three genuinely different pieces -- +23% bonus damage, +16% rage generation, -21% battlerage
-- cooldown -- and collapsing them into one number does not tell you which to wear, it tells
-- you which the WEIGHTS happen to prefer. The weights are a guess; the category split is a
-- fact about the gear.
--
-- Each stat belongs to exactly one category, so a category score is a strict subset of the
-- total and the two can never disagree about what an item does.
gearAudit.CATEGORIES = {
  { key = "damage",  label = "Damage",     colour = "indian_red",
    stats = { "addDmgPct", "bonusDmgPct", "burst", "ignorePct", "critChancePct",
              "critDmgPct", "critDotPct", "celerity", "execute",
              "berserkPct", "berserkTakenPct", "lowHealthDmgPct" } },
  { key = "rage",    label = "Rage / BR",  colour = "gold",
    stats = { "rageGenPct", "brRageGenPct", "brCooldownPct", "brDmgPct" } },
  { key = "defence", label = "Defensive",  colour = "cyan",
    stats = { "hpPct", "hpRegenPct", "dmgReductionPct", "resistPct", "bleedDmgPct",
              "wpRegenPct", "manaRegenPct", "blackoutPct", "healOnKillPct", "staggerPct", "entanglePct",
              "enduranceRegenPct", "weaknessPct", "lokiPct" } },
  -- What helps no fight, and is still not the same thing as the three above
  { key = "other",   label = "Other",      colour = "grey",
    stats = { "respawnFastPct", "respawnSlowPct" } },
}

-- Which category owns a stat, or nil for one deliberately left out of the split (XP loss).
function gearAudit.statCategory(stat)
  for _, cat in ipairs(gearAudit.CATEGORIES) do
    for _, st in ipairs(cat.stats) do
      if st == stat then return cat.key end
    end
  end
  return nil
end

-- Score `scored` restricted to one category. Reuses calculateScore's breakdown rather than
-- re-deriving the arithmetic: two implementations of the same sum WILL drift, and the one
-- nobody looks at is the one that goes wrong.
function gearAudit.categoryScore(scored, catKey)
  local _, breakdown = gearAudit.calculateScore(scored)
  local total = 0
  for _, row in ipairs(breakdown) do
    if gearAudit.statCategory(row.key) == catKey then total = total + row.points end
  end
  return total
end

-- The one category of a piece: where it has the most points (at equal points the first of the table).
-- nil when no category has points.
function gearAudit.categoryOf(scored)
  local best, most = nil, 0
  for _, cat in ipairs(gearAudit.CATEGORIES) do
    local points = gearAudit.categoryScore(scored, cat.key)
    if points > most then best, most = cat, points end
  end
  return best
end

-- { [slot] = { [category] = { {gear, score}, ... sorted desc } } }
-- `topN` defaults to 3: enough to see whether the best is a clear winner or a coin toss.
function gearAudit.bisByCategory(topN)
  topN = tonumber(topN) or 3
  local out = {}
  for id, gear in pairs(gearAudit.data or {}) do
    local slot = gear.slot
    if slot and slot ~= "" then
      local scored = gearAudit.scoreGear(gear)
      out[slot] = out[slot] or {}
      for _, cat in ipairs(gearAudit.CATEGORIES) do
        local sc = gearAudit.categoryScore(scored, cat.key)
        if sc > 0 then -- an item with nothing in this category is not a candidate for it
          out[slot][cat.key] = out[slot][cat.key] or {}
          table.insert(out[slot][cat.key], { id = id, gear = gear, score = sc })
        end
      end
    end
  end
  for _, cats in pairs(out) do
    for _, items in pairs(cats) do
      table.sort(items, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return gearAudit.tieBreak(a.gear, b.gear)
      end)
      while #items > topN do table.remove(items) end
    end
  end
  return out
end

-- Render the per-category BiS. One block per slot; the category word stands once, in front of its
-- first piece, and its runners-up follow on their own rows: the question "what do I wear on my chest if
-- I want rage?" is answered by looking at one group.
function gearAudit.showBisByCategory(topN)
  if not gearAudit.data or not next(gearAudit.data) then
    gearAudit.echo("No gear data. Run 'gearaudit' to collect or 'gearaudit load' to load saved data.")
    return
  end
  local bis = gearAudit.bisByCategory(topN)
  local slots = {}
  for _, slot in ipairs(sortedSlots(bis)) do slots[#slots + 1] = slot end

  local idW = 2
  for _, slot in ipairs(slots) do
    for _, items in pairs(bis[slot]) do
      for _, it in ipairs(items) do idW = math.max(idW, #tostring(it.id)) end
    end
  end

  gearAudit.echo("BIS BY CATEGORY -- the best of each slot for damage, rage, defence and the rest")
  rule()
  cecho("\n<grey>" .. padR("", 12) .. padL("ID", idW) .. "  " .. padL("SCORE", 5) .. "   EFFECT")
  for _, slot in ipairs(slots) do
    cecho("\n\n<white>" .. slot:upper())
    local any = false
    for _, cat in ipairs(gearAudit.CATEGORIES) do
      local items = bis[slot][cat.key]
      for i, it in ipairs(items or {}) do
        any = true
        local effect, raw = gearAudit.briefEffect(it.gear)
        local lead, leadLen = build({
          { "  " .. padR(i == 1 and cat.label or "", 10), "grey" },
          { padL(it.id, idW) .. "  " .. padL(string.format("%.1f", it.score), 5) .. " " },
        })
        effectRows(lead, leadLen, effect, raw)
      end
    end
    if not any then cecho("\n<grey>  nothing scored in any category") end
  end
  rule()
  footer({ "? the game's own words, no short form yet", "score = the points of the whole piece in that category" }, { "gearaudit score ID", "gearaudit bis", "gearaudit detail ID" })
end

-- ---------------------------------------------------------------------------
-- TOTAL GEAR BONUSES -- the game's own summary (v4.7.231)
-- ---------------------------------------------------------------------------
-- User: "We can do the command gear audit in game and capture this ... which should already
-- set it automatically."
--
-- The game prints a rolled-up total of everything worn, and one line carries a number we were
-- asking the user to type by hand:
--
--   "Your attacks will deal 23% bonus damage so long as you have 40 battlerage or more."
--
-- That IS the rage floor. `bash floor 40` was always a manual restatement of something the
-- game had already told us, and a manual restatement goes stale the moment the gear changes.
-- Reading it from the summary means the floor is right by construction.
--
-- Triggered on the LINE, not on a command. The command that produces this block has not been
-- confirmed, and guessing one is how `BOONS` and `PERFORMANCE` shipped as invalid commands
-- earlier in this project -- a bad command is worse than a missing one, because it times out
-- and takes a real behaviour with it. Whatever the user types, we read the result.
gearAudit.totals = gearAudit.totals or {}

-- The line that names the rage threshold. Returns pct, threshold (both numbers) or nil.
function gearAudit.parseRageThreshold(line)
  if type(line) ~= "string" then return nil end
  local pct, rage = line:match("^Your attacks will deal (%d+)%% bonus damage so long as you have (%d+) battlerage or more")
  if not pct then return nil end
  return tonumber(pct), tonumber(rage)
end

-- A FLOOR FROM A TOWER-ONLY PIECE HOLDS ONLY IN THE TOWER (2026-12-21). The probe of the chestplate prints, on the next
-- line, "This effect persists only within the waters of the Mnemosyne." That line marks `ataxiaBasher.rageFloorTower`,
-- and ataxiaBasher_rageAfford drops the floor outside. Without the line the floor holds everywhere, as before. Whether
-- the TOTAL BONUSES summary prints it has not been captured. "Next line" is the count of game lines
-- (ataxiaTemp.gameLine): another bonus's own limit further down must not mark this floor.
local TOWER_ONLY = "This effect persists only within the waters of the Mnemosyne."
-- MAX_FLOOR mirrors the `bash floor` alias: rage caps at 100 and the priciest gated ability
-- costs 54 under rageraze, so a floor above 46 makes that ability unaffordable forever and a
-- rotation that banks for an unaffordable cast stops producing battlerage at all. If gear
-- ever demands more than that, honour the cap and say so rather than silently wedging.
local MAX_FLOOR = 46

local function markTower()
  ataxiaBasher.rageFloorTower = true
  gearAudit.echo("That piece works only in the Mnemosyne: the rage floor holds only there.")
end

-- The floor that an earlier version saved has no mark. Judged once, from the worn chest piece of the audit.
function gearAudit.markTowerFloor()
  local B = ataxiaBasher
  if not B or B.rageFloorTowerChecked or B.rageFloorSavedForBerserkersEdge then return end
  if not tonumber(B.rageFloor) or not next(gearAudit.data or {}) then return end
  B.rageFloorTowerChecked = true
  for _, gear in pairs(gearAudit.data) do
    if gear.worn and gear.slot == "chest" and gear.constraint == "mnemosyne" then
      for _, sentence in ipairs((gearAudit.effectLines(gear.effects))) do
        local _, rage = gearAudit.parseRageThreshold(sentence)
        if rage and math.min(rage, MAX_FLOOR) == tonumber(B.rageFloor) then return markTower() end
      end
    end
  end
end

-- A GEAR PROBE PRINTS THE SAME SENTENCE, for a piece we do not wear (2026-12-15): probe 11206 is
-- "unequipped" and says "... so long as you have 40 battlerage or more". Trigger 380 hands over the
-- sentence, the probe's `Status:` line above it, the rules, the pager line and the prompt. An unworn
-- status counts until its probe ends: at the second rule after it (the one that closes Effects), or at
-- a prompt that does not stand between two pages. No clock: a pager and lag took longer than one.
-- An audit probes every piece, so it sets nothing.
function gearAudit.onFloorLine(line, prompt)
  if gearAudit.state.phase == "PROBING" then gearAudit.probeStatus = nil; return nil end
  local st = gearAudit.probeStatus
  if prompt then
    if st and st.paging then st.paging = false else gearAudit.probeStatus = nil end
    return nil
  end
  if type(line) ~= "string" then return nil end
  if line:find("^%[Type MORE") then
    if st then st.paging = true end
  elseif line:find("^Status:") then
    gearAudit.probeStatus = { worn = line:match("^Status:%s+(%a+)") == "equipped", rules = 0 }
  elseif line:find("^%-%-%-") then
    if st then
      st.rules = st.rules + 1
      if st.rules >= 2 then gearAudit.probeStatus = nil end
    end
  elseif line == TOWER_ONLY then
    local at = gearAudit.floorAt
    gearAudit.floorAt = nil
    if at and ataxiaTemp and ataxiaTemp.gameLine == at + 1 then markTower() end
  elseif not st or st.worn then
    return gearAudit.applyRageThreshold(line)
  end
  return nil
end

-- Apply it. Returns the floor set, or nil when nothing changed.
function gearAudit.applyRageThreshold(line)
  local pct, rage = gearAudit.parseRageThreshold(line)
  if not rage then return nil end
  gearAudit.totals.bonusDmgPct = pct
  gearAudit.totals.rageThreshold = rage

  ataxiaBasher = ataxiaBasher or {}
  -- The mark belongs to the sentence read now: its own next line sets it again.
  ataxiaBasher.rageFloorTower, ataxiaBasher.rageFloorTowerChecked = nil, true
  gearAudit.floorAt = ataxiaTemp and ataxiaTemp.gameLine
  local want = rage
  local capped = false
  if want > MAX_FLOOR then want, capped = MAX_FLOOR, true end

  if ataxiaBasher.rageFloor == want then return want end -- already correct: stay silent
  ataxiaBasher.rageFloor = want
  gearAudit.echo("Gear pays <green>+" .. tostring(pct) .. "%<reset> damage at <gold>" .. rage
    .. "<reset> battlerage -- rage floor set to <gold>" .. want .. "<reset> automatically."
    .. (capped and (" (capped from " .. rage .. "; above " .. MAX_FLOOR
        .. " the priciest battlerage could never fire)") or ""))
  return want
end

-- Score a single gear item
function gearAudit.scoreItem(gearId)
  local gear = gearAudit.data[tonumber(gearId)]
  if not gear then return 0, {}, {} end
  local scored = gearAudit.scoreGear(gear)
  local score, breakdown = gearAudit.calculateScore(scored)
  return score, breakdown, scored
end

-- Is this piece (or this row of the list, which has the short name only) of the set that the player named?
local function inSet(gear, filterSet)
  local want = filterSet:lower()
  return (gear.set ~= nil and gear.set:lower():find(want, 1, true) ~= nil)
    or (gear.setCode ~= nil and gear.setCode:lower():find(want, 1, true) ~= nil)
end

-- Group all items by slot, sorted by score desc within each slot
-- filterSet: optional set name to filter by
-- Returns: { [slot] = { {gear=..., score=..., breakdown=..., rank=...}, ... } }
-- `data`: another table of pieces than gearAudit.data (optional)
function gearAudit.getBisBySlot(filterSet, data)
  local bySlot = {}

  for id, gear in pairs(data or gearAudit.data) do
    if gear.slot then
      if not filterSet or (gear.set and inSet(gear, filterSet)) then
        local scored = gearAudit.scoreGear(gear)
        local score, breakdown = gearAudit.calculateScore(scored)
        bySlot[gear.slot] = bySlot[gear.slot] or {}
        table.insert(bySlot[gear.slot], {
          gear = gear, score = score, breakdown = breakdown, scored = scored
        })
      end
    end
  end

  -- Sort each slot by score descending, assign ranks
  for slot, items in pairs(bySlot) do
    table.sort(items, function(a, b)
      if a.score ~= b.score then return a.score > b.score end
      return gearAudit.tieBreak(a.gear, b.gear)
    end)
    for i, item in ipairs(items) do
      item.rank = i
    end
  end

  return bySlot
end

--------------------------------------------------------------------------------
-- JUNK RECOMMENDATIONS
--------------------------------------------------------------------------------

-- What a piece's effect says that gives no points: a line that is no sentence of the game, and a
-- sentence with no pattern. A piece with one of them is worth something we cannot judge, so it is never
-- recommended. A sentence that only names a limit is read when the scorer knows that limit; the list's
-- Constraint column (cut short, and a discount already) answers for ONE that it does not know.
-- A number with a decimal point is not read either: every pattern takes whole numbers, and some would read "7.5%" as 5.
local function sentencesOf(lines)
  local out = {}
  for sentence in (table.concat(lines, " "):gsub("([%.!?])%s+", "%1\n") .. "\n"):gmatch("([^\n]+)\n") do out[#out + 1] = sentence end
  return out
end
function gearAudit.unreadEffects(gear)
  local good, out = gearAudit.effectLines(gear.effects)
  if #good == 0 and #out == 0 then return { "(no effect recorded)" } end
  local column = gear.constraint ~= nil and gear.constraint ~= "mnemosyne"
  for _, sentence in ipairs(sentencesOf(good)) do
    local scored = gearAudit.scoreEffect({ sentence })
    local _, breakdown = gearAudit.calculateScore(scored)
    if sentence:find("%d%.%d") then
      out[#out + 1] = sentence
    elseif #breakdown == 0 then
      local known = scored.condition ~= nil or scored.brCondition
      if not known and column and (sentence:find("^This effect persists only") or sentence:find("requires you to ")
          or sentence:find("^This effect requires that you ") or sentence:find("^This effect is only active in ")) then
        known, column = true, false
      end
      -- How often it can happen: no limit and no effect of its own (the weight counts it, or the burst's cooldown)
      if sentence:find("^This effect has a %d+ second cooldown before it can trigger again%.$") then known = true end
      if not known then out[#out + 1] = sentence end
    end
  end
  return out
end

-- How many effects of a piece give points, counted sentence by sentence: the same kind twice is two. The price of the
-- berserker effect is no effect of its own.
function gearAudit.effectCount(gear)
  local n = 0
  for _, sentence in ipairs(sentencesOf((gearAudit.effectLines(gear.effects)))) do
    local _, breakdown = gearAudit.calculateScore(gearAudit.scoreEffect({ sentence }))
    for _, b in ipairs(breakdown) do if b.key ~= "berserkTakenPct" then n = n + 1 end end
  end
  return n
end
-- Can the keep rule compare this piece with another one? The game's own DEDUP skips a piece with more than one effect
-- "due to complexity and no reasonable way to resolve a comparison" (HELP GEAR).
local function comparable(gear) return #gearAudit.unreadEffects(gear) == 0 and gearAudit.effectCount(gear) <= 1 end

-- Why a piece must be left alone, or nil. The game's two headings are known since 2026-12-21; how a
-- PRESERVED piece looks, and a tag of the player's own, has not been captured. So each of these asks for
-- what an ordinary piece shows, not for a mark we would have to guess: anything else is left alone.
function gearAudit.heldBack(gear)
  if gear.worn then return "equipped" end
  if gear.stale then return "not read whole, or changed since the audit" end
  if gear.status ~= "unequipped" then return "with a status that is not plain 'unequipped' (preserved?)" end
  if gear.group or (gear.tag and gear.tag ~= "junk") then return "under a tag of your own" end
  if gear.unknownFields then return "with a probe line that LEVI does not know" end
  -- A piece that had the junk tag when it was probed offers only [Equip] (126, 2026-12-21).
  if not gear.links or not (gear.tag == "junk" or gear.links:find("[Mark as junk]", 1, true)) then return "with no 'Mark as junk' in the probe" end
  for link in gear.links:gmatch("%[(.-)%]") do
    if link ~= "Equip" and link ~= "Mark as junk" then return "with a probe link that LEVI does not know" end
  end
  if gear.word or (gear.denizenType
      and not table.concat(gear.effects or {}, " "):lower():find(gear.denizenType:lower(), 1, true)) then
    return "with a [word] that is no denizen type of its effect"
  end
  if #gearAudit.unreadEffects(gear) > 0 then return "with an effect that LEVI cannot score" end
  if gearAudit.effectCount(gear) > 1 then return "with more than one effect, which LEVI cannot compare" end
  return nil
end

-- What the game pays for a piece: the months left x 2/3, rounded down.
function gearAudit.worthOf(gear)
  return math.floor((tonumber(gear.monthsLeft) or 0) * gearAudit.config.scrapShare + 1e-6)
end

-- The kind of a piece: its place (constraint), its condition and the game's own effect sentences with the numbers masked.
-- Another stat, damage type or resistance, another denizen type, another place is another kind: no number says which one is
-- better, and a Buckawn piece does nothing against gnolls.
local function kindOf(gear, scored)
  local words = (table.concat(gear.effects or {}, " "):gsub("%d+", "#"))
  return tostring(gear.constraint) .. "~" .. tostring(scored.condition) .. "~" .. words
end

-- The group in which a piece competes: its set, its slot, its one category and its kind (the maintainer, 2026-12-21: each kind
-- keeps its own best piece). A trinket has no set. A piece with no known set, or with no points in a category, competes with nobody.
local function groupOf(gear, scored)
  local cat = gearAudit.categoryOf(scored)
  local set = (gear.slot == "trinket") and "none" or gear.setCode or gear.set
  if not cat or not set then return nil end
  return set .. "|" .. gear.slot .. "|" .. cat.key .. "|" .. kindOf(gear, scored), cat
end

-- THE KEEP RULE (the maintainer, 2026-12-21: "only keep 1 per set per category that is the best"; later that day: each KIND
-- keeps its own best). Per set, slot, category and kind the best `keepPerSet` stay. A piece that we WEAR always stays, and takes a place first.
-- One that beats the worn one (more points; or as many, and then rarity, months) is never scrap: it is reported, so
-- that the player can wear it. A piece is scrapped only for a piece of its own kind.
-- One that is left alone takes no place: a good piece must not go because of one that LEVI cannot judge.
-- THE JUNK TAG CHANGES NOTHING HERE. Nobody knows who gave it (the player, or a run that was cut off), so a tagged piece is
-- judged like any other one, and one that the rule keeps is named: `kept`.
--   scraps = { {gear, score, bisScore, slot, set, category, worth, keeper, reason}, ... }
--   held   = { [reason] = count }      (equipped is one of them; untagged pieces only)
--   plan   = { kept = {{gear, why}...} under the junk tag, better = {{gear, worn}...}, stay = count }
function gearAudit.getScrapRecommendations(filterSet, data)
  local groups, order, held = {}, {}, {}
  local plan = { kept = {}, better = {}, stay = 0 }
  local function kept(gear, why)
    if gear.junk and not gear.worn then plan.kept[#plan.kept + 1] = { gear = gear, why = why }; return true end
    return false
  end
  for _, items in pairs(gearAudit.getBisBySlot(filterSet, data)) do
    for _, item in ipairs(items) do -- the best first
      local gear = item.gear
      local why = gearAudit.heldBack(gear)
      local key, cat = groupOf(gear, item.scored)
      if not why and not key then why = "with no set or no category" end
      if why and not kept(gear, why) then held[why] = (held[why] or 0) + 1 end
      if key and (not why or (gear.worn and not gear.stale and comparable(gear))) then
        if not groups[key] then groups[key] = { cat = cat, worn = {}, free = {} }; order[#order + 1] = key end
        table.insert(gear.worn and groups[key].worn or groups[key].free, item)
      end
    end
  end

  local scraps, keepN = {}, gearAudit.config.keepPerSet
  table.sort(order)
  for _, key in ipairs(order) do
    local g = groups[key]
    local keeper = g.worn[1] or g.free[1]
    local places, worn, stays = keepN - #g.worn, g.worn[1], {}
    for _, w in ipairs(g.worn) do stays[#stays + 1] = w end
    for _, item in ipairs(g.free) do
      local twin -- a piece that stays, with as many points (it is of the same kind: the group says so)
      for _, k in ipairs(stays) do
        if k.score == item.score then twin = k end
      end
      if places > 0 then
        places, stays[#stays + 1] = places - 1, item
        if not kept(item.gear, "the best of its kind in its set, slot and category") then plan.stay = plan.stay + 1 end
      elseif worn and (item.score > worn.score or (twin == worn and gearAudit.tieBreak(item.gear, worn.gear))) then
        if not kept(item.gear, "better or lasts longer than " .. worn.gear.id .. ", which you wear") then
          plan.stay = plan.stay + 1
          plan.better[#plan.better + 1] = { gear = item.gear, worn = worn.gear }
        end
      else
        scraps[#scraps + 1] = {
          gear = item.gear, score = item.score, bisScore = keeper.score, slot = item.gear.slot,
          set = item.gear.set or item.gear.setCode, category = g.cat, worth = gearAudit.worthOf(item.gear),
          keeper = (twin or keeper).gear, reason = "not the best of its kind in its set, slot and category",
        }
      end
    end
  end

  -- By slot, then the worst first
  table.sort(scraps, function(a, b)
    if a.slot ~= b.slot then return a.slot < b.slot end
    if a.score ~= b.score then return a.score < b.score end
    return gearAudit.tieBreak(b.gear, a.gear)
  end)
  table.sort(plan.kept, function(a, b) return a.gear.id < b.gear.id end)
  table.sort(plan.better, function(a, b) return a.gear.id < b.gear.id end)
  return scraps, held, plan
end

--------------------------------------------------------------------------------
-- BiS DISPLAY FUNCTIONS
--------------------------------------------------------------------------------

-- `goes`: the keep rule lets this piece go.
local function bisTag(rank, goes)
  if rank == 1 then return "BiS" end
  return goes and "LOW" or "KEEP"
end

-- The word says the rank, so BiS and KEEP are both white (green is the worn star); LOW is quiet grey.
local function bisTagColor(tag)
  if tag == "LOW" then return "grey" end
  return "white"
end

local function setNameOf(gear)
  return (gear.slot == "trinket") and "N/A" or (gear.set or "Unknown")
end

-- Full BiS analysis display: one block per slot, the pieces of each set under the set's name.
function gearAudit.displayBis(slotFilter)
  local bySlot = gearAudit.getBisBySlot()

  if gearAudit.tableSize(bySlot) == 0 then
    gearAudit.echo("No gear data. Run 'gearaudit' to collect or 'gearaudit load' to load saved data.")
    return
  end

  local slots = {}
  for _, slot in ipairs(sortedSlots(bySlot)) do
    if not slotFilter or slot:lower() == slotFilter:lower() then slots[#slots + 1] = slot end
  end
  if #slots == 0 then
    gearAudit.echo("BIS -- no slot '" .. safe(slotFilter, 24) .. "' in the audit.")
    gearAudit.echo("Slots: " .. table.concat(sortedSlots(bySlot), ", "))
    return
  end

  local idW, rarW, total = 2, 3, 0
  for _, slot in ipairs(slots) do
    for _, item in ipairs(bySlot[slot]) do
      total = total + 1
      idW = math.max(idW, #tostring(item.gear.id or 0))
      rarW = math.max(rarW, #rarityCode(item.gear.rarity))
    end
  end

  gearAudit.echo("BIS -- best piece per set and slot for PvE bashing: <white>" .. total .. "<NavajoWhite> pieces in <white>"
    .. #slots .. "<NavajoWhite> slot" .. (#slots == 1 and "" or "s"))
  local goes, scraps = {}, gearAudit.getScrapRecommendations()
  for _, sc in ipairs(scraps) do goes[sc.gear.id] = true end
  rule()
  cecho("\n<grey>  " .. padL("#", 3) .. " " .. padR("TAG", 4) .. " " .. padL("ID", idW) .. " " .. padL("SCORE", 5) .. "  "
    .. padR("RAR", rarW) .. "   EFFECT")

  for _, slot in ipairs(slots) do
    local items = bySlot[slot]
    local top = items[1]
    cecho("\n\n<white>" .. slot:upper() .. "<grey>  " .. #items .. " piece" .. (#items == 1 and "" or "s")
      .. ", best overall <white>" .. (top.gear.id or 0) .. "<grey> (" .. scoreText(top.gear, top.score)
      .. (top.gear.slot == "trinket" and "" or (", " .. safe(setNameOf(top.gear)))) .. ")")

    -- Group by set, in the order of each set's best piece
    local bySet, setOrder = {}, {}
    for _, item in ipairs(items) do
      local setName = setNameOf(item.gear)
      if not bySet[setName] then
        bySet[setName] = {}
        table.insert(setOrder, setName)
      end
      table.insert(bySet[setName], item)
    end

    for _, setName in ipairs(setOrder) do
      local setItems = bySet[setName]
      if setName ~= "N/A" then cecho("\n<grey>  " .. safe(setName):upper() .. " <white>" .. #setItems) end
      for i, item in ipairs(setItems) do
        local tag = bisTag(i, goes[item.gear.id])
        local rar = rarityCode(item.gear.rarity)
        local effect, raw = gearAudit.briefEffect(item.gear)
        local lead, leadLen = build({
          { item.gear.worn and "*" or " ", "green" },
          { " " .. padL("#" .. i, 3) .. " ", "white" },
          { padR(tag, 4), bisTagColor(tag) },
          { " " .. padL(item.gear.id or 0, idW) .. " " .. padL(scoreText(item.gear, item.score), 5) .. "  ", "white" },
          { padR(rar, rarW), rarityColour(rar) },
          { " ", "white" },
        })
        effectRows(lead, leadLen, effect, raw)
      end
    end
  end
  rule()
  footer({ "* worn", "? the game's own words, no short form yet", "- no points LEVI can read",
    "BiS: best of its set", "KEEP: it stays", "LOW: a better one stays" },
    { "gearaudit score ID", "gearaudit cat", "gearaudit scrap" })
end

-- Single item score breakdown
function gearAudit.displayScore(gearId)
  local id = tonumber(gearId)
  if not id then
    gearAudit.echo("Invalid gear ID: " .. safe(gearId))
    return
  end

  local gear = gearAudit.data[id]
  if not gear then
    gearAudit.echo("Gear ID " .. id .. " not found.")
    return
  end

  local score, breakdown, scored = gearAudit.scoreItem(id)
  local function field(label, value) cecho("\n<grey>  " .. padR(label, 10) .. "<white>" .. value) end

  gearAudit.echo("SCORE -- <white>" .. id .. "<NavajoWhite> " .. safe(gear.name or "Unknown") .. ": <white>"
    .. string.format("%.1f", score) .. "<NavajoWhite> points")
  rule()
  field("set", safe(setNameOf(gear)))
  field("slot", safe(gear.slot or "Unknown") .. "   <grey>rarity <white>" .. safe(gear.rarity or "?")
    .. "   <grey>months left <white>" .. tostring(gear.monthsLeft or "?"))

  local rankText
  if gear.slot then
    local slotItems = gearAudit.getBisBySlot()[gear.slot]
    for _, item in ipairs(slotItems or {}) do
      if item.gear.id == id then rankText = "#" .. item.rank .. " of " .. #slotItems .. " in " .. gear.slot:upper(); break end
    end
  end
  if rankText then field("rank", rankText) end

  if scored.conditional then
    local cond = scored.condition or (scored.brCondition and "Battlerage" or "Unknown")
    -- The same choice as calculateScore: a place limit outranks the battlerage share.
    local w = gearAudit.config.bisWeights
    local place = scored.condition and scored.condition ~= "Mnemosyne"
    local mult = (scored.brCondition and not place) and w.brMult or w.conditionalMult
    field("condition", safe(cond) .. "   <grey>points x<white>" .. string.format("%.1f", mult))
  end

  cecho("\n<grey>" .. string.format("  %-24s %-14s %6s %6s %7s", "STAT", "VALUE", "WEIGHT", "MULT", "POINTS"))
  if #breakdown == 0 then
    cecho("\n<grey>  (no scorable stat found: the points are 0.0; see the effect with <cyan>gearaudit detail " .. id .. "<grey>)")
  else
    for _, b in ipairs(breakdown) do
      local valStr = b.note or string.format("+%g", b.value)
      cecho(string.format("\n<white>  %-24s %-14s %6.1f %6.1f %7.1f", b.stat, valStr, b.weight, b.mult, b.points))
    end
  end
  cecho("\n<grey>  " .. string.rep("-", 24 + 1 + 14 + 1 + 6 + 1 + 6 + 1 + 7))
  cecho(string.format("\n<white>  %-24s %-14s %6s %6s %7.1f", "TOTAL", "", "", "", score))
  footer(nil, { "gearaudit detail " .. id, "gearaudit bis", "gearaudit cat" })
end

--------------------------------------------------------------------------------
-- SCRAP: `gearaudit scrap` shows, `gearaudit scrap go` does it
--------------------------------------------------------------------------------
-- `go` is the player's own order, typed by the player (2026-12-21). A wrong scrap cannot be undone, so nothing
-- is destroyed until the game's own answers agree:
--   1. GEAR LIST ALL: the audit may be an hour old. The keep rule judges every unworn piece of it, the tagged ones too.
--   2. GEAR JUNK <ids>, and GEAR LIST ALL again: THE GATE (gearAudit.scrapGate).
--   3. GEAR CLEANUP JUNK: each (#id) that it would scrap was shown as going, none is missing, no line is unknown,
--      and the sum fits under the most ephemera that we can hold.
--   4. GEAR LIST ALL once more, and THE GATE again, on the list that the game sent about listSettle (1.5 s) before the CONFIRM.
--      A GEAR JUNK or WEAR that the player types in that window is not seen.
-- Only then goes GEAR CLEANUP JUNK CONFIRM. Any doubt, a silence or `gearaudit stop`: no CONFIRM, the reason, and
-- GEAR UNTAG for what this run tagged.
-- THE INVARIANT: a piece goes only while the list just read shows, untagged, the better one that stays in its place; or when
-- the player said `tagged` for it. LEVI remembers no tags: a tag that a cut-off run left behind meets the same rule.

local function capOf(st) return st.ephemeraCap or 999 end

-- The two commands need an audit of this session. Returns true, or says why not.
local function auditReady(doing)
  local audit = gearAudit.audit
  local why
  if gearAudit.state.phase ~= "IDLE" then
    why = "an audit, a scrap or a restore is running. Try again when it is done."
  elseif not audit then
    why = "the gear data is not from this session. Type <cyan>gearaudit<NavajoWhite> first."
  elseif not audit.complete then
    why = "the last audit is incomplete (" .. audit.misses .. " piece(s) with no good probe), so LEVI cannot compare your gear. "
      .. "Type <cyan>gearaudit<NavajoWhite> again."
  end
  if why then gearAudit.echo("Nothing " .. doing .. ": " .. why) end
  return why == nil
end

function gearAudit.heldText(held)
  local out = {}
  for why, n in pairs(held) do out[#out + 1] = n .. " " .. why end
  table.sort(out)
  return #out > 0 and ("Left alone: " .. table.concat(out, "; ") .. ".") or nil
end

local function sendIds(command, ids)
  local batch = gearAudit.config.junkBatch
  for i = 1, #ids, batch do send(command .. " " .. table.concat(ids, " ", i, math.min(i + batch - 1, #ids))) end
end

-- A command with many ids: each row is one command that can be typed.
local function idCommands(command, ids)
  for i = 1, #ids, 12 do
    cecho("\n  <cyan>" .. command .. " " .. table.concat(ids, " ", i, math.min(i + 11, #ids)))
  end
  cecho("\n")
end

local function idText(ids)
  table.sort(ids)
  return "#" .. table.concat(ids, ", #")
end

-- Is this list row still the piece that the audit (or an earlier list) showed? A GEAR TRANSFORM changes it, a restore only the months.
local SAME = { "slot", "rarity", "listEffect", "constraint", "monthsMax", "setCode" }
local function sameKind(gear, row)
  for _, k in ipairs(SAME) do if gear[k] ~= row[k] then return false end end
  return true
end
-- The same, and no months were added.
local function unchanged(gear, row) return sameKind(gear, row) and (gear.monthsLeft or 0) >= row.monthsLeft end

-- What goes, from the audit and the list that was read just now:
--   go / wait = recommendations with no tag yet (wait: they would pass the most ephemera that we can hold, the lowest worth first)
--   junk    = recommendations that have the junk tag already
--   kept    = under the junk tag, but the keep rule keeps them (or we wear them): nothing goes until the player decides
--   named   = with `tagged`, the player's explicit yes: those of `kept` that go too. None of them holds a place in its group,
--             so the best one of the others stays
--   outside = under the junk tag, of another set than the one asked for. GEAR CLEANUP JUNK takes every tagged piece
--   changed = pieces that we wear and that the audit does not know as they are now: no judgement is possible
function gearAudit.scrapPlan(filterSet, st, tagged)
  local plan = { go = {}, wait = {}, junk = {}, kept = {}, named = {}, outside = {}, changed = {}, filter = filterSet, tagged = tagged,
    have = st.ephemera or 0, cap = capOf(st), junkWorth = 0, goWorth = 0, waitWorth = 0 }
  local view, new = {}, 0
  for id, row in pairs(st.staged) do
    local gear = gearAudit.data[id]
    if gear then
      local copy = {}
      for k, v in pairs(gear) do copy[k] = v end
      copy.worn, copy.group, copy.junk, copy.monthsLeft = row.worn, row.group or gear.group, row.junk, row.monthsLeft
      copy.stale = gear.stale
      if row.worn then
        if not sameKind(gear, row) then plan.changed[#plan.changed + 1] = id end -- a restore of what we wear changes nothing here
      elseif not unchanged(gear, row) then
        copy.stale = true
      end
      view[id] = copy
    elseif row.worn then
      plan.changed[#plan.changed + 1] = id
    end
    if row.junk and row.worn then
      table.insert(plan.kept, { gear = view[id] or row, why = "you wear it" })
    elseif row.junk and filterSet and not inSet(view[id] or row, filterSet) then
      table.insert(plan.outside, view[id] or row)
    elseif not gear and row.junk then
      table.insert(tagged and plan.named or plan.kept, { gear = row, why = "newer than the audit" })
    elseif not gear and not row.worn then
      new = new + 1
    end
  end

  -- With `tagged` a kept piece goes. Then its place is free, and the rule must judge the others again.
  local scraps, held, more
  repeat
    scraps, held, more = gearAudit.getScrapRecommendations(filterSet, view)
    for _, k in ipairs(more.kept) do
      table.insert(tagged and plan.named or plan.kept, k)
      if tagged then view[k.gear.id] = nil end
    end
  until not tagged or #more.kept == 0
  if new > 0 then held["newer than the audit"] = new end
  plan.held, plan.better, plan.stay = held, more.better, more.stay

  for _, k in ipairs(plan.named) do plan.junkWorth = plan.junkWorth + gearAudit.worthOf(k.gear) end
  local byWorth = {}
  for _, sc in ipairs(scraps) do
    if sc.gear.junk then
      plan.junk[#plan.junk + 1], plan.junkWorth = sc, plan.junkWorth + sc.worth
    else
      byWorth[#byWorth + 1], plan.goWorth = sc, plan.goWorth + sc.worth
    end
  end
  -- The most that we can hold: the pieces of the lowest worth wait. A tagged one cannot wait.
  table.sort(byWorth, function(a, b)
    if a.worth ~= b.worth then return a.worth < b.worth end
    return a.gear.id < b.gear.id
  end)
  local waits = {}
  for _, sc in ipairs(byWorth) do
    if plan.have + plan.junkWorth + plan.goWorth <= plan.cap then break end
    waits[sc], plan.goWorth, plan.waitWorth = true, plan.goWorth - sc.worth, plan.waitWorth + sc.worth
  end
  for _, sc in ipairs(scraps) do if not sc.gear.junk then table.insert(waits[sc] and plan.wait or plan.go, sc) end end

  plan.total = plan.have + plan.junkWorth + plan.goWorth
  plan.count = #plan.go + #plan.junk + #plan.named
  plan.tooMuch = plan.total > plan.cap
  plan.blocked = plan.tooMuch or #plan.outside > 0 or #plan.kept > 0
  table.sort(plan.changed)
  table.sort(plan.outside, function(a, b) return a.id < b.id end)
  for _, list in ipairs({ plan.kept, plan.named }) do table.sort(list, function(a, b) return a.gear.id < b.gear.id end) end
  return plan
end

-- One block per set, slot and category: the piece that stays, and under it the pieces that go.
function gearAudit.showScrap(plan)
  local idW, monW = 2, 6
  local function months(gear) return tostring(gear.monthsLeft or "?") .. "/" .. tostring(gear.monthsMax or "?") end
  local function measure(gear) idW, monW = math.max(idW, #tostring(gear.id)), math.max(monW, #months(gear)) end
  for _, list in ipairs({ plan.go, plan.wait, plan.junk }) do
    for _, sc in ipairs(list) do measure(sc.gear); measure(sc.keeper) end
  end
  for _, gear in ipairs(plan.outside) do measure(gear) end
  for _, list in ipairs({ plan.kept, plan.named }) do for _, x in ipairs(list) do measure(x.gear) end end

  local function row(word, colour, gear, worth)
    local effect, raw = gearAudit.briefEffect(gear)
    local lead, leadLen = build({
      { gear.worn and "*" or gear.junk and "j" or " ", gear.worn and "green" or "grey" }, { " " .. padR(word, 5), colour },
      { "  " .. padL(gear.id, idW) .. "  " .. padL(months(gear), monW) .. "  " .. padL(worth or "", 5) .. " ", "white" },
    })
    effectRows(lead, leadLen, effect, raw)
  end

  -- The headline counts everything that `go` destroys.
  local all, before = plan.count, #plan.junk + #plan.named
  gearAudit.echo("SCRAP" .. (plan.filter and (", only set '" .. safe(plan.filter, 24) .. "'") or "") .. " -- "
    .. (plan.blocked and "nothing goes yet, the reason is below"
      or ("<white>" .. all .. "<NavajoWhite> piece" .. (all == 1 and " goes" or "s go")
        .. (before > 0 and (" (<white>" .. before .. "<NavajoWhite> had the junk tag before)") or ""))))
  rule()
  cecho("\n<grey>  Of each set, slot, category and kind the best <white>" .. gearAudit.config.keepPerSet .. "<grey> stays, and every piece that you wear.")
  if all + #plan.wait + #plan.outside + #plan.kept > 0 then
    cecho("\n<grey>  " .. padR("WHAT", 5) .. "  " .. padL("ID", idW) .. "  " .. padL("MONTHS", monW) .. "  " .. padL("WORTH", 5) .. "   EFFECT")
  end

  local blocks, order = {}, {}
  local function gather(word, list)
    for _, sc in ipairs(list) do
      local label = ((sc.slot == "trinket") and "Trinkets" or safe(sc.set or "Unknown set") .. " -- " .. sc.slot) .. ", " .. sc.category.label
      -- one block per kind: its own keeper (a kind keeps its own best, so a group of one label can have several keepers)
      local key = label .. "\0" .. tostring(sc.keeper.id)
      if not blocks[key] then blocks[key] = { label = label, keeper = sc.keeper, rows = {} }; order[#order + 1] = key end
      table.insert(blocks[key].rows, { word = word, sc = sc })
    end
  end
  gather("goes", plan.go); gather("goes", plan.junk); gather("waits", plan.wait)
  table.sort(order)
  for _, key in ipairs(order) do
    local b = blocks[key]
    cecho("\n\n<grey>" .. b.label:upper())
    row("stays", "green", b.keeper)
    table.sort(b.rows, function(x, y)
      if x.sc.score ~= y.sc.score then return x.sc.score > y.sc.score end
      return gearAudit.tieBreak(x.sc.gear, y.sc.gear)
    end)
    for _, x in ipairs(b.rows) do row(x.word, x.word == "goes" and "indian_red" or "goldenrod", x.sc.gear, x.sc.worth) end
  end

  -- Under the junk tag, but the rule keeps it: the reason, and the command that keeps it
  local function against(list, word, colour)
    for _, k in ipairs(list) do
      row(word, colour, k.gear, gearAudit.worthOf(k.gear))
      cecho("\n<grey>         " .. k.why .. "; <cyan>GEAR UNTAG " .. k.gear.id .. "<grey> keeps it")
    end
  end
  if #plan.kept > 0 then
    cecho("\n\n<grey>UNDER THE JUNK TAG, BUT THE KEEP RULE KEEPS THEM -- GEAR CLEANUP JUNK would take them, so nothing goes yet")
    against(plan.kept, "stops", "goldenrod")
    if not plan.tagged then
      cecho("\n<grey>  To scrap them all the same: <cyan>gearaudit scrap tagged<grey> shows it, <cyan>gearaudit scrap go tagged<grey> does it.")
    end
  end
  if #plan.named > 0 then
    cecho("\n\n<grey>UNDER THE JUNK TAG, AND YOU SAID 'tagged' -- the keep rule keeps them, and they go")
    against(plan.named, "goes", "indian_red")
  end
  if #plan.outside > 0 then
    cecho("\n\n<grey>THE JUNK TAG OUTSIDE THIS SET -- GEAR CLEANUP JUNK takes these too, so a scrap of one set must wait")
    for _, gear in ipairs(plan.outside) do row("stops", "goldenrod", gear, gearAudit.worthOf(gear)) end
    cecho("\n<grey>  Take the tag off, or scrap all sets (<cyan>gearaudit scrap go<grey>):")
    local ids = {}
    for _, gear in ipairs(plan.outside) do ids[#ids + 1] = gear.id end
    idCommands("GEAR UNTAG", ids)
  end
  rule()

  cecho("\n<grey>  ephemera   <white>" .. (plan.goWorth + plan.junkWorth) .. "<grey> from <white>" .. (#plan.go + #plan.junk)
    .. "<grey> pieces + <white>" .. plan.have .. "<grey> held = <white>" .. plan.total .. "<grey> of <white>" .. plan.cap .. "<grey> at most")
  if #plan.wait > 0 then
    cecho("\n  <goldenrod>WAIT<grey> -- all of them would pass <white>" .. plan.cap .. "<grey>, so <white>" .. #plan.wait
      .. "<grey> of the lowest worth wait (<white>" .. plan.waitWorth .. "<grey>). This run does not scrap them.")
    cecho("\n<grey>  Spend ephemera first (<cyan>gearaudit restore go<grey>), then ask again.")
  end
  if plan.tooMuch then
    cecho("\n  <indian_red>FULL<grey> -- the pieces under the junk tag alone pass <white>" .. plan.cap
      .. "<grey>. Spend ephemera first: <cyan>gearaudit restore go<grey>.")
  end
  for _, b in ipairs(plan.better) do
    cecho("\n<grey>  <white>" .. b.gear.id .. "<grey> is better or lasts longer than <white>" .. b.worn.id .. "<grey>, which you wear in its place: both stay.")
  end
  local leftAlone = gearAudit.heldText(plan.held)
  for _, l in ipairs(leftAlone and gearAudit.wrapText(leftAlone, gearAudit.viewWidth() - 2) or {}) do cecho("\n<grey>  " .. l) end
end

-- A scrap that stops. Before the CONFIRM the tags of this run come off again; after it nobody knows but the game.
function gearAudit.scrapFailed(job, why, offline)
  if job.confirmed then
    gearAudit.audit = nil -- what we know may be gone
    gearAudit.echo("<indian_red>NOT SURE<NavajoWhite> -- GEAR CLEANUP JUNK CONFIRM went out, and LEVI did not see the result: " .. why)
    gearAudit.echo("Look at <cyan>GEAR LIST ALL<NavajoWhite>, then type <cyan>gearaudit<NavajoWhite> again.")
    return
  end
  gearAudit.echo("<indian_red>Nothing scrapped<NavajoWhite>: " .. why)
  if #job.tagged == 0 then return end
  local function commands(ids, why)
    table.sort(ids)
    gearAudit.echo("<white>" .. #ids .. "<NavajoWhite> piece(s) " .. why .. " To take it off:")
    idCommands("GEAR UNTAG", ids)
  end
  if offline then return commands(job.tagged, "may have the junk tag from this run.") end
  gearAudit.echo("LEVI takes the junk tag off the <white>" .. #job.tagged .. "<NavajoWhite> piece(s) of this run again (GEAR UNTAG).")
  sendIds("GEAR UNTAG", job.tagged)
  -- One look at the list: did the tags come off?
  gearAudit.readList(function()
    local st, still = gearAudit.state, {}
    gearAudit.cleanup()
    st.phase = "IDLE"
    if #st.unread > 0 then return commands(job.tagged, "may still have the junk tag: the list did not parse.") end
    for _, id in ipairs(job.tagged) do if st.staged[id] and st.staged[id].junk then still[#still + 1] = id end end
    if #still > 0 then commands(still, "still have the junk tag.") end
  end, { onFail = function() commands(job.tagged, "may still have the junk tag: LEVI did not see the list.") end })
end

-- `gearaudit scrap [set] [go] [tagged]`
function gearAudit.displayScrap(filterSet, go, tagged)
  if not auditReady("scrapped") then return end
  if filterSet and not next(gearAudit.getBisBySlot(filterSet)) then
    gearAudit.echo("Nothing scrapped: no set in the audit has '" .. safe(filterSet, 24) .. "' in its name.")
    return
  end
  local job = { tagged = {} }
  job.onFail = function(why, offline) gearAudit.scrapFailed(job, why, offline) end
  gearAudit.echo("Reading your gear list again...")
  gearAudit.readList(function() gearAudit.scrapListed(filterSet, go, job, tagged) end, job)
end

-- A row that holds a piece and does not parse stops everything: it may be one of ours.
local function unreadRows(st)
  if #st.unread == 0 then return false end
  gearAudit.fail(#st.unread .. " row(s) of your gear list did not parse. Please send us these lines:")
  showRaw(st.unread)
  return true
end

function gearAudit.scrapListed(filterSet, go, job, tagged)
  local st = gearAudit.state
  if unreadRows(st) then return end
  -- An error in the plan or its display must end the run with a reason: cleanup() kills the list timeout,
  -- so a bare error here would leave the phase at LISTING with no timer.
  local ok, plan = pcall(gearAudit.scrapPlan, filterSet, st, tagged)
  if not ok then return gearAudit.fail("the scrap plan failed (" .. safe(tostring(plan), 120) .. "). Nothing is scrapped.") end
  gearAudit.cleanup()
  if #plan.changed > 0 then -- the piece that we wear holds the place of its group
    return gearAudit.fail("you wear " .. idText(plan.changed) .. ", and the audit does not know it as it is now. Type <cyan>gearaudit<NavajoWhite> again.")
  end
  local shown, err = pcall(gearAudit.showScrap, plan)
  if not shown then return gearAudit.fail("the scrap list could not be shown (" .. safe(tostring(err), 120) .. "). Nothing is scrapped.") end

  if not go or plan.count == 0 or plan.blocked then
    st.phase = "IDLE"
    if go and #plan.outside > 0 then
      gearAudit.echo("<indian_red>Nothing scrapped<NavajoWhite>: <white>" .. #plan.outside .. "<NavajoWhite> piece(s) outside this set have the junk tag, "
        .. "and the game scraps all junk at once.")
    elseif go and #plan.kept > 0 then
      local ids = {}
      for _, k in ipairs(plan.kept) do ids[#ids + 1] = k.gear.id end
      gearAudit.echo("<indian_red>Nothing scrapped<NavajoWhite>: <white>" .. #ids .. "<NavajoWhite> piece(s) have the junk tag, but the keep rule keeps them. To keep them:")
      idCommands("GEAR UNTAG", ids)
      if not tagged then gearAudit.echo("To scrap them all the same: <cyan>gearaudit scrap go tagged<NavajoWhite>.") end
    elseif plan.count == 0 and not plan.blocked then
      cecho("\n<grey>  Nothing to scrap.\n")
    elseif go then
      gearAudit.echo("<indian_red>Nothing scrapped<NavajoWhite>: there is no room for the ephemera.")
    else
      cecho("\n<grey>  Nothing has changed yet. To keep a piece, give it a tag of your own: <cyan>GEAR TAG ID KEEP<grey>.")
      footer({ "* worn", "j has the junk tag" }, { "gearaudit scrap" .. ((filterSet and #plan.outside == 0) and (" " .. safe(filterSet, 24)) or "")
        .. ((#plan.kept > 0 and not tagged) and " tagged" or tagged and " go tagged" or " go"), "gearaudit detail ID", "gearaudit restore" })
    end
    return
  end

  -- What this run showed: each piece that goes, and the one that stays in its place (none for a piece that the player named)
  job.start, job.going, job.count = st.staged, {}, plan.count
  for _, k in ipairs(plan.named) do job.going[k.gear.id] = { named = true } end
  for _, list in ipairs({ plan.junk, plan.go }) do
    for _, sc in ipairs(list) do job.going[sc.gear.id] = { keeper = sc.keeper.id } end
  end
  for _, sc in ipairs(plan.go) do job.tagged[#job.tagged + 1] = sc.gear.id end
  sendIds("GEAR JUNK", job.tagged)
  gearAudit.readList(function() gearAudit.scrapTagged(job) end, job)
end

-- Does piece `k` still hold the place of piece `id`? The same group (set, slot, category, kind), and more points; or as many, and not the weaker one of the two.
local function holdsPlace(k, id, staged)
  local function claim(n)
    local gear, copy = gearAudit.data[n], {}
    if not gear then return nil end
    for key, v in pairs(gear) do copy[key] = v end
    copy.monthsLeft = staged[n].monthsLeft
    local scored = gearAudit.scoreGear(copy)
    return { gear = copy, scored = scored, score = (gearAudit.calculateScore(scored)), group = groupOf(copy, scored) }
  end
  local a, b = claim(k), claim(id)
  if not a or not b or a.group == nil or a.group ~= b.group then return false end
  return a.score > b.score or (a.score == b.score and not gearAudit.tieBreak(b.gear, a.gear))
end

-- THE GATE. It believes only the list that was just read: `staged`, against what this run showed. Returns the reason to stop, or nil.
function gearAudit.scrapGate(job, staged)
  local bad = { lacks = {}, strange = {}, worn = {}, changed = {}, alone = {}, untagged = {} }
  local function add(kind, id) table.insert(bad[kind], id) end
  local n = 0
  for id in pairs(job.start) do if not staged[id] then add("lacks", id) end end
  for id, row in pairs(staged) do
    if row.junk then
      n = n + 1
      local g = job.going[id]
      local k = g and g.keeper and staged[g.keeper]
      if not g then add("strange", id)
      elseif row.worn then add("worn", id)
      elseif not job.start[id] or not unchanged(job.start[id], row) then add("changed", id)
      elseif not g.named and not (k and not k.junk and unchanged(job.start[g.keeper], k) and holdsPlace(g.keeper, id, staged)) then add("alone", id)
      end
    end
  end
  for id in pairs(job.going) do if not (staged[id] and staged[id].junk) then add("untagged", id) end end
  for _, x in ipairs({
    { "lacks", "the list does not show ", " any more: it is not the whole list, or your gear changed." },
    { "strange", "the junk tag is on ", " too, and this run did not show that." },
    { "worn", "you wear ", " now." },
    { "changed", "", " is not the piece any more that this run showed." },
    { "alone", "the better piece that stays instead of ", " is gone, tagged or changed." },
    { "untagged", "the list does not show ", " under the junk tag." },
  }) do
    if #bad[x[1]] > 0 then return x[2] .. idText(bad[x[1]]) .. x[3] end
  end
  if n ~= job.count then return "the list has " .. n .. " pieces under the junk tag, and this run showed " .. job.count .. "." end
  return nil
end

-- The list after GEAR JUNK
function gearAudit.scrapTagged(job)
  local st = gearAudit.state
  if unreadRows(st) then return end
  local why = gearAudit.scrapGate(job, st.staged)
  if why then return gearAudit.fail(why) end
  job.have, job.cap = st.ephemera, capOf(st)
  gearAudit.cleanup()
  gearAudit.askCleanup(job)
end

-- GEAR CLEANUP JUNK without CONFIRM: what the game would scrap. Captured 2026-12-21:
--   Cleaning up your junk would scrap 3 pieces of gear:
--      fallen adventurer's boots of the blighted traveller (#126), worth 6
--   Together they are worth 31 arcane ephemera.
--   Enter GEAR CLEANUP JUNK CONFIRM to scrap them.
-- Every other line of the answer is kept: HELP GEAR says that it warns when the most ephemera would be passed, and
-- how that reads is not known.
function gearAudit.askCleanup(job)
  gearAudit.init()
  local st = gearAudit.state
  st.phase, st.job = "CLEANING", job
  st.answer = { rows = {}, unknown = {} }
  table.insert(st.triggers, tempRegexTrigger([[^.+$]], function() gearAudit.cleanupLine(line) end))
  table.insert(st.timers, tempTimer(gearAudit.config.answerTimeout, function()
    if gearAudit.state == st and st.phase == "CLEANING" then
      gearAudit.fail("GEAR CLEANUP JUNK gave no answer that LEVI knows in " .. gearAudit.config.answerTimeout .. " seconds.")
    end
  end))
  send("GEAR CLEANUP JUNK")
end

function gearAudit.cleanupLine(ln)
  local st = gearAudit.state
  local a = st.answer
  if st.phase ~= "CLEANING" or not a then return end
  if isPrompt and isPrompt() then
    if a.paging then a.paging = false
    elseif a.count then gearAudit.cleanupJudge()
    else a.unknown = {} end -- a chat line before the answer
    return
  end
  if ln:find("^%[Type MORE") then a.paging = true; send("MORE", false); return end
  local count = ln:match("^Cleaning up your junk would scrap (%d+) pieces? of gear:%s*$")
  if count and not a.count then a.count = tonumber(count); return end
  if a.count and not a.asked then
    local id, worth = ln:match("^%s*%S.* %(#(%d+)%), worth (%d+)%s*$")
    if id then a.rows[#a.rows + 1] = { id = tonumber(id), worth = tonumber(worth) }; return end
    local sum = ln:match("^%u[%a ]* worth (%d+) arcane ephemera%.%s*$") -- how it reads for ONE piece is not captured
    if sum and not a.sum then a.sum = tonumber(sum); return end
    if ln:match("^Enter GEAR CLEANUP JUNK CONFIRM to scrap %a+%.%s*$") then a.asked = true; return end
  end
  a.unknown[#a.unknown + 1] = ln
end

-- The whole answer stands. Returns nil and the sum when every piece is accounted for; else the reason to stop.
function gearAudit.cleanupDoubt(a, job)
  if #a.unknown > 0 then return "the game said something that LEVI does not know: " .. safe(a.unknown[1]) end
  if not a.asked then return "the answer to GEAR CLEANUP JUNK did not end as LEVI knows it." end
  local seen, sum, strange, missing = {}, 0, {}, {}
  for _, r in ipairs(a.rows) do
    if seen[r.id] then return "the game named #" .. r.id .. " twice." end
    seen[r.id], sum = true, sum + r.worth
    if not job.going[r.id] then strange[#strange + 1] = r.id end
  end
  for id in pairs(job.going) do if not seen[id] then missing[#missing + 1] = id end end
  if #strange > 0 then return "the game would also scrap " .. idText(strange) .. ", and LEVI did not choose that." end
  if #missing > 0 then return "the game would not scrap " .. idText(missing) .. " (preserved?). Keep it out (GEAR UNTAG ID, then GEAR TAG ID KEEP), then try again." end
  if a.count ~= #a.rows then return "the game counts " .. a.count .. " pieces and names " .. #a.rows .. "." end
  if a.sum ~= sum and not (a.sum == nil and #a.rows == 1) then return "the game's sum is not the sum of its pieces (" .. sum .. ")." end
  return gearAudit.capDoubt(job, sum), sum
end
function gearAudit.capDoubt(job, sum)
  if job.have + sum <= job.cap then return nil end
  return sum .. " ephemera and the " .. job.have .. " that you hold pass " .. job.cap .. ". Spend some first (gearaudit restore go)."
end

function gearAudit.cleanupJudge()
  local st = gearAudit.state
  local job = st.job
  local why, sum = gearAudit.cleanupDoubt(st.answer, job)
  if why then return gearAudit.fail(why) end

  gearAudit.cleanup()
  job.sum = sum
  gearAudit.readList(function() gearAudit.scrapConfirm(job) end, job)
end

-- The last list before the CONFIRM: the gate again. The game sent it about listSettle (1.5 s) before; a GEAR JUNK or WEAR typed in that window is not seen.
function gearAudit.scrapConfirm(job)
  local st = gearAudit.state
  if unreadRows(st) then return end
  job.have, job.cap, job.listed = st.ephemera, capOf(st), st.staged
  local why = gearAudit.scrapGate(job, st.staged) or gearAudit.capDoubt(job, job.sum)
  if why then return gearAudit.fail(why) end

  gearAudit.cleanup()
  gearAudit.init()
  st = gearAudit.state
  st.phase, st.job, job.confirmed = "CONFIRMING", job, true
  gearAudit.echo("Each piece is accounted for. Scrapping them now.")
  send("GEAR CLEANUP JUNK CONFIRM")
  -- How the game answers that is not captured. So its list is the judge.
  local known = {}
  for id, row in pairs(job.listed) do if not job.going[id] then known[id] = row end end
  table.insert(st.timers, tempTimer(gearAudit.config.listSettle, function()
    gearAudit.readList(function() gearAudit.scrapDone(job) end, job, known)
  end))
end

-- The list just before the CONFIRM is the measure. A list that lacks another piece proves nothing: it may be a part of the list.
function gearAudit.scrapDone(job)
  local st = gearAudit.state
  if unreadRows(st) then return end
  local gone, still, tagged, lacks = 0, {}, {}, {}
  for id in pairs(job.listed) do
    local row = st.staged[id]
    if not job.going[id] then
      if not row then lacks[#lacks + 1] = id end
    elseif not row then
      gone = gone + 1
    else
      still[#still + 1] = id
      if row.junk then tagged[#tagged + 1] = id end
    end
  end
  if #lacks > 0 then
    return gearAudit.fail("the list after it does not show " .. idText(lacks) .. ". Either it is not the whole list, or these are gone too.")
  end
  gearAudit.cleanup()
  st.phase = "IDLE"
  for id, row in pairs(st.staged) do if gearAudit.data[id] then gearAudit.data[id].junk = row.junk end end
  for id in pairs(job.going) do if not st.staged[id] then gearAudit.data[id] = nil end end
  gearAudit.echo((#still == 0 and "<green>DONE" or "<indian_red>FAILED") .. "<NavajoWhite> -- <white>" .. gone .. "<NavajoWhite> piece"
    .. (gone == 1 and "" or "s") .. " scrapped; ephemera <white>" .. job.have .. "<NavajoWhite> -> <white>" .. st.ephemera
    .. "<NavajoWhite> (the game named <white>" .. job.sum .. "<NavajoWhite>); <white>" .. gearAudit.tableSize(st.staged) .. "<NavajoWhite> pieces left.")
  if #still > 0 then gearAudit.echo("Still in the list: " .. idText(still) .. ".") end
  if #tagged > 0 then
    table.sort(tagged)
    gearAudit.echo("Still under the junk tag. To take it off:")
    idCommands("GEAR UNTAG", tagged)
  end
  if gone > 0 and next(gearAudit.data) then gearAudit.save() end
  gearAudit.echo("Next: <cyan>gearaudit restore<NavajoWhite> shows what the ephemera can do for the gear that you wear.")
end

--------------------------------------------------------------------------------
-- RESTORE: `gearaudit restore` shows, `gearaudit restore go` does it
--------------------------------------------------------------------------------
-- Only for gear that we WEAR, the fewest months left first, one at a time. Known (HELP GEAR, AB ARMOURSMITHING RESTORE):
-- 3.5 s of balance, three times for a piece, only below its maximum; it adds the whole maximum to what is left and
-- charges for all the months that it adds. NOT known: the price of a month, and any sentence of the answer.
-- So the list is the judge: the months went up and the ephemera went down, or we stop.

-- gearAudit.restoreRate = ephemera a month, once a restore of this session has shown it. Never saved.
local ESTIMATED_RATE = 1

function gearAudit.restorePrice(monthsMax)
  return math.ceil(monthsMax * (gearAudit.restoreRate or ESTIMATED_RATE) - 1e-6), gearAudit.restoreRate == nil
end

-- The worn pieces of a list, with what the probe knew about them. `pay` = what happens to each when we go
-- down the list and stop at the first one that is not paid for.
function gearAudit.restorePlan(st)
  local rows, left, stopped = {}, st.ephemera or 0, false
  for id, row in pairs(st.staged) do
    if row.worn then
      local gear = gearAudit.data[id]
      rows[#rows + 1] = { id = id, row = row, gear = gear or row, restored = gear and gear.restored }
    end
  end
  table.sort(rows, function(a, b)
    if a.row.monthsLeft ~= b.row.monthsLeft then return a.row.monthsLeft < b.row.monthsLeft end
    return a.id < b.id
  end)
  local plan = { rows = rows, have = left, cap = capOf(st), cost = 0, paid = 0, open = 0 }
  for _, r in ipairs(rows) do
    r.price, r.estimate = gearAudit.restorePrice(r.row.monthsMax)
    if r.row.monthsLeft >= r.row.monthsMax then r.pay = "full"
    elseif r.restored and r.restored >= gearAudit.config.maxRestores then r.pay = "used up"
    else
      plan.open = plan.open + 1
      if not stopped and r.price <= left then
        r.pay, left = "yes", left - r.price
        plan.cost, plan.paid = plan.cost + r.price, plan.paid + 1
      else
        r.pay, stopped = "no", true
      end
    end
  end
  return plan
end

function gearAudit.showRestore(plan)
  local idW, monW = 2, 6
  for _, r in ipairs(plan.rows) do
    idW = math.max(idW, #tostring(r.id))
    monW = math.max(monW, #(r.row.monthsLeft .. "/" .. r.row.monthsMax))
  end
  gearAudit.echo("RESTORE -- the <white>" .. #plan.rows .. "<NavajoWhite> piece" .. (#plan.rows == 1 and "" or "s")
    .. " that you wear, the fewest months left first")
  rule()
  cecho("\n<grey>  " .. padL("ID", idW) .. "  " .. padR("SLOT", 7) .. "  " .. padL("MONTHS", monW) .. "  USED  " .. padL("PRICE", 5) .. "   "
    .. padR("PAID", 7) .. "   EFFECT")
  local first -- the first one that the ephemera does not pay for
  for _, r in ipairs(plan.rows) do
    if r.pay == "no" then first = first or r end
    local pay = (r.pay == "no" and r.estimate) and "unsure" or r.pay
    local effect, raw = gearAudit.briefEffect(r.gear)
    local lead, leadLen = build({
      { "  " .. padL(r.id, idW) .. "  " .. padR(r.row.slot, 7) .. "  " .. padL(r.row.monthsLeft .. "/" .. r.row.monthsMax, monW) .. "   "
        .. (r.restored or "?") .. "/" .. gearAudit.config.maxRestores .. "  " .. padL(r.price, 5), "white" },
      { r.estimate and "?" or " ", "gold" }, { "  " .. padR(pay, 7) .. " ", pay == "yes" and "green" or "grey" },
    })
    effectRows(lead, leadLen, effect, raw)
  end
  rule()
  cecho("\n<grey>  ephemera   <white>" .. plan.have .. "<grey> held of <white>" .. plan.cap .. "<grey> at most; "
    .. (gearAudit.restoreRate and "" or "by the estimate ") .. "it pays for <white>" .. plan.paid
    .. "<grey> of <white>" .. plan.open .. "<grey> (<white>" .. plan.cost .. "<grey>)")
  if gearAudit.restoreRate then
    cecho("\n<grey>  price      " .. string.format("<white>%.2f<grey> ephemera for each month of the maximum, seen in this session", gearAudit.restoreRate))
  else
    cecho("\n<grey>  price      <gold>?<grey> an ESTIMATE: <white>" .. ESTIMATED_RATE
      .. "<grey> ephemera for each month of the maximum. The first restore shows the real one.")
  end
  if first and first.estimate then
    cecho("\n<grey>  UNSURE     the estimate for <white>" .. first.id .. "<grey> (<white>" .. first.price
      .. "<grey>) is above what is left. To try it all the same: <cyan>GEAR RESTORE " .. first.id)
  end
  cecho("\n<grey>  A restore adds the whole maximum to the months left. USED: how many of its 3 restorations are gone.")
end

-- Why we must not restore now, or nil. AB: it needs balance and equilibrium, and we must stand.
function gearAudit.restoreBusy()
  local n = ataxiaNightly
  if (ataxiaBasher and ataxiaBasher.inMnemosyne == true) or (n and n.inWade and n.inWade()) then return "you are in the tower" end
  if ataxiaBasher and ataxiaBasher.enabled then return "the basher is on" end
  if n and n.inFight and n.inFight() then return "a fight is on, or was on two minutes ago" end
  if ataxia and ataxia.afflictions and ataxia.afflictions.prone then return "you are prone" end
  return nil
end

local function balanced()
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  return v ~= nil and v.bal == "1" and v.eq == "1"
end

-- `gearaudit restore [go]`
function gearAudit.displayRestore(go)
  if not auditReady("restored") then return end
  local busy = go and gearAudit.restoreBusy()
  if busy then
    gearAudit.echo("Nothing restored: " .. busy .. ".")
    return
  end
  local job = { go = go, done = 0, spent = 0 }
  job.onFail = function(why) gearAudit.restoreEnd(job, "<indian_red>STOPPED<NavajoWhite> -- " .. why) end
  gearAudit.echo("Reading your gear list again...")
  gearAudit.readList(function() gearAudit.restoreListed(job) end, job)
end

function gearAudit.restoreEnd(job, text)
  gearAudit.cleanup()
  gearAudit.state.phase = "IDLE"
  gearAudit.echo(text)
  if job.sent then
    gearAudit.echo("GEAR RESTORE " .. job.sent.id .. " went out, and LEVI did not see what it did. Look at <cyan>GEAR LIST EQUIPPED<NavajoWhite>.")
    if #job.heard > 0 then
      gearAudit.echo("What came after it (please send us these lines):")
      showRaw(job.heard)
    end
  end
  if job.go then
    gearAudit.echo("<white>" .. job.done .. "<NavajoWhite> piece" .. (job.done == 1 and "" or "s") .. " restored for <white>"
      .. job.spent .. "<NavajoWhite> ephemera.")
  end
  if job.done > 0 then gearAudit.save() end
end

-- Phase RESTORING: after `first` seconds, wait until balance and equilibrium are up, then read the list.
local function listWhenBalanced(job, first)
  local st = gearAudit.state
  st.phase, st.job = "RESTORING", job
  local waited = 0
  local function look()
    if gearAudit.state ~= st or st.phase ~= "RESTORING" then return end
    if balanced() then
      gearAudit.cleanup()
      return gearAudit.readList(function() gearAudit.restoreListed(job) end, job)
    end
    waited = waited + 0.5
    if waited > gearAudit.config.balanceTimeout then
      return gearAudit.fail("balance or equilibrium did not come back in " .. gearAudit.config.balanceTimeout .. " seconds.")
    end
    table.insert(st.timers, tempTimer(0.5, look))
  end
  table.insert(st.timers, tempTimer(first, look))
end

-- A list is here: judge the restore before it (if one went out), then send the next one.
function gearAudit.restoreListed(job)
  local st = gearAudit.state
  if unreadRows(st) then return end
  gearAudit.cleanup()

  local was = job.sent
  if was then
    local row = st.staged[was.id]
    if not row or not row.worn then return gearAudit.fail("#" .. was.id .. " is no longer in the list as a piece that you wear.") end
    local cost = was.have - st.ephemera
    if row.monthsLeft <= was.months or cost <= 0 then
      return gearAudit.fail("the months of #" .. was.id .. " went from " .. was.months .. " to " .. row.monthsLeft .. " and the ephemera from "
        .. was.have .. " to " .. st.ephemera .. ": that is no restore.")
    end
    job.sent, job.done, job.spent = nil, job.done + 1, job.spent + cost
    gearAudit.restoreRate = cost / row.monthsMax
    local gear = gearAudit.data[was.id]
    if gear then gear.monthsLeft, gear.restored = row.monthsLeft, gear.restored and gear.restored + 1 end
    gearAudit.echo("<green>DONE<NavajoWhite> -- <white>" .. was.id .. "<NavajoWhite>: <white>" .. was.months .. "<NavajoWhite> -> <white>" .. row.monthsLeft
      .. "<NavajoWhite> months for <white>" .. cost .. "<NavajoWhite> ephemera ("
      .. string.format("%.2f", gearAudit.restoreRate) .. " a month of the maximum); <white>" .. st.ephemera .. "<NavajoWhite> held.")
  end

  local plan = gearAudit.restorePlan(st)
  if not job.shown then gearAudit.showRestore(plan); job.shown = true end
  if not job.go then
    st.phase = "IDLE"
    footer({ "? an estimate", "PAID: in this order, until the first that is not paid for" },
      { "gearaudit restore go", "gearaudit scrap", "gearaudit detail ID" })
    return
  end

  local nextOne
  for _, r in ipairs(plan.rows) do
    if r.pay == "yes" or r.pay == "no" then nextOne = r; break end
  end
  if not nextOne then return gearAudit.restoreEnd(job, "RESTORE -- no piece that you wear can be restored now.") end
  if nextOne.pay == "no" and nextOne.estimate then -- nobody has seen the price yet, so this is no refusal of the game
    return gearAudit.restoreEnd(job, "RESTORE -- LEVI stops at <white>" .. nextOne.id .. "<NavajoWhite>: its ESTIMATE of <white>" .. nextOne.price
      .. "<NavajoWhite> is above the <white>" .. plan.have .. "<NavajoWhite> that you hold. The real price is not known. To try it: <cyan>GEAR RESTORE "
      .. nextOne.id .. "<NavajoWhite>.")
  elseif nextOne.pay == "no" then
    return gearAudit.restoreEnd(job, "RESTORE -- the next one, <white>" .. nextOne.id .. "<NavajoWhite>, costs <white>" .. nextOne.price
      .. "<NavajoWhite> and you hold <white>" .. plan.have .. "<NavajoWhite>.")
  end
  if not balanced() then return listWhenBalanced(job, 0.5) end -- the list is old when the balance is back: read it again
  local busy = gearAudit.restoreBusy()
  if busy then return gearAudit.fail(busy .. ".") end

  job.sent, job.heard = { id = nextOne.id, months = nextOne.row.monthsLeft, have = plan.have }, {}
  table.insert(st.triggers, tempRegexTrigger([[^.+$]], function()
    if not (isPrompt and isPrompt()) and #job.heard < 10 then job.heard[#job.heard + 1] = line end
  end))
  send("GEAR RESTORE " .. nextOne.id)
  listWhenBalanced(job, gearAudit.config.restoreWait)
end

--------------------------------------------------------------------------------
-- LISTING PHASE - Parse GEAR LIST ALL output
--------------------------------------------------------------------------------

-- One row of the list since ANNOUNCE #5873 (kb/raw/live/gear_list_probe_help_2026-12-15.txt):
--   ID      Effect                       Constraint     Slot     Set        Months
--   5057    [Buckawn] damage 7%          -              hands    adventurer 44/47
--   *16085  (rare) cauterise 24%         mnemosyne      feet     dungeoneer 136/155
--   9916    celerity 2                   moghedu underg feet     moghedu    2/66
-- `constraintCol` is where the header prints "Constraint": effect and constraint both hold single
-- spaces, and a full effect column leaves one space between them. Returns the piece, or nil.
local SLOTS = { head = true, hands = true, feet = true, chest = true, trinket = true }
local CONSTRAINT_COL = 38
function gearAudit.parseListRow(ln, constraintCol)
  local star, id, start, body, slot, setCode, left, max =
    ln:match("^(%*?)(%d+)%s+()(%S.-)%s+(%a+)%s+(%S+)%s+(%d+)/(%d+)%s*$")
  if not id or not SLOTS[slot] then return nil end

  local at = (constraintCol or CONSTRAINT_COL) - start + 1 -- where the constraint starts inside `body`
  local effect, constraint
  if at > 1 and body:sub(at - 1, at - 1) == " " and body:sub(at, at):match("%S") then
    effect, constraint = body:sub(1, at - 1):match("^(.-)%s*$"), body:sub(at)
  else
    effect, constraint = body:match("^(%S.-)%s%s+(%S.*)$")
  end
  if not effect or effect == "" then return nil end

  -- "(rare)" and "(remnant)" are the marks we know. Another mark in brackets is a row we cannot read.
  local rarity = "common"
  local mark, rest = effect:match("^%((.-)%)%s*(.*)$")
  if mark then
    if (mark ~= "rare" and mark ~= "remnant") or rest == "" then return nil end
    rarity, effect = mark, rest
  end

  return {
    id = tonumber(id), worn = star == "*", rarity = rarity,
    listEffect = effect,
    -- "[Undead] damage 5%" and "[Tash'la] resist 6%" name a denizen type. Any other "[word]" is unknown.
    denizenType = effect:match("^%[(.-)%]%s+damage%s") or effect:match("^%[(.-)%]%s+resist%s"),
    word = not effect:find("^%[.-%]%s+damage%s") and not effect:find("^%[.-%]%s+resist%s") and effect:match("^%[(.-)%]") or nil,
    constraint = constraint ~= "-" and constraint or nil,
    slot = slot, setCode = setCode, monthsLeft = tonumber(left), monthsMax = tonumber(max),
  }
end

-- Every line while the list prints. HELP GEAR: the list is grouped "by tag, alphabetically, untagged,
-- then junk last". The game's own two headings (`Untagged:` and the junk one) were captured on 2026-12-21.
-- Nothing else is silent: a line that holds a piece and does not parse is kept and reported, and any other
-- line above a row that is no row is taken for a heading, a tag of the player: the pieces below it are never marked.
local UNTAGGED = "^Untagged:%s*$"
local JUNK_TAG = "^Junk %(GEAR CLEANUP JUNK to scrap%):%s*$"
--
-- The list is OURS only from its header on. A prompt parts the game's answers: a line of chat before
-- the prompt is no heading, and a list that stops at a prompt without its last line was not the whole
-- list (an answer to a GEAR LIST <slot> typed before). Reading then starts again at the next header.
local function startList(st)
  for _, k in ipairs({ "inList", "paging", "listingComplete" }) do st[k] = false end
  st.staged, st.probeQueue, st.unread, st.heldUnread = {}, {}, {}, {}
  st.groupMark, st.headerRule, st.junkMark = nil, nil, nil
  if st.settle then killTimer(st.settle); st.settle = nil end
end

local function keepUnread(st)
  for _, ln in ipairs(st.heldUnread) do st.unread[#st.unread + 1] = ln end
  st.heldUnread = {}
end

function gearAudit.listLine(ln)
  local st = gearAudit.state
  if st.phase ~= "LISTING" then return end

  if isPrompt and isPrompt() then
    st.pending, st.heldUnread = nil, {}
    if st.inList and not st.paging and not st.listingComplete then startList(st) end
    return
  end

  if ln:match("^ID%s+Effect%s+Constraint%s+Slot%s+Set%s+Months") then
    if st.listingComplete then startList(st) end -- a second list: the one before answered another command
    st.inList, st.headerRule, st.constraintCol = true, true, ln:find("Constraint", 1, true)
    return
  end
  if not st.inList or st.listingComplete then st.pending = ln; return end

  if ln:find("^%[Type MORE") then
    keepUnread(st)
    st.groupMark, st.pending = st.pending or st.groupMark, nil
    st.paging = true
    send("MORE", false)
    return
  end

  local ephemera, cap = ln:match("^You possess (%d+)/(%d+) arcane ephemera")
  if ephemera then
    keepUnread(st)
    st.ephemera, st.ephemeraCap = tonumber(ephemera), tonumber(cap)
    st.listingComplete = true
    st.settle = tempTimer(gearAudit.config.listSettle, function() st.settle = nil; gearAudit.listRead() end)
    table.insert(st.timers, st.settle)
    return
  end

  if st.headerRule and ln:match("^%-+%s*$") then st.headerRule = nil; return end

  if ln:match(UNTAGGED) or ln:match(JUNK_TAG) then
    keepUnread(st)
    st.paging, st.groupMark, st.pending = false, nil, nil
    st.junkMark = ln:match(JUNK_TAG) ~= nil
    return
  end

  local row = gearAudit.parseListRow(ln, st.constraintCol)
  if row then
    keepUnread(st)
    st.paging = false
    if st.pending then st.junkMark = nil end -- a heading that is not the game's own
    st.groupMark, st.pending = st.pending or st.groupMark, nil
    row.group, row.junk = st.groupMark, st.junkMark or nil
    if not st.staged[row.id] then table.insert(st.probeQueue, row.id) end
    st.staged[row.id] = row
  elseif ln:match("^%*?%d+%s") or ln:match("%d+/%d+") then
    table.insert(st.heldUnread, ln)
  else
    st.pending = ln
  end
end

-- GEAR LIST <slot>, EQUIPPED or UNEQUIPPED show one kind only. If the gear that we know has another
-- kind too, this is no full list, whatever its last line says.
local KINDS = { function(g) return g.slot end, function(g) return g.worn == true end }
local function looksFiltered(staged, known)
  for _, kind in ipairs(KINDS) do
    local one, mixed
    for _, g in pairs(staged) do
      if one == nil then one = kind(g) elseif one ~= kind(g) then mixed = true end
    end
    if one ~= nil and not mixed then
      for _, g in pairs(known) do
        if kind(g) ~= nil and kind(g) ~= one then return true end
      end
    end
  end
  return false
end

function gearAudit.listRead()
  local st = gearAudit.state
  if st.phase ~= "LISTING" then return end
  if looksFiltered(st.staged, st.known or gearAudit.data) then
    gearAudit.fail("the game showed only one slot, or only gear that you wear, or none of it. If that is all your gear "
      .. "now, type <cyan>gearaudit clear<NavajoWhite> and then <cyan>gearaudit<NavajoWhite>.")
    return
  end
  st.onList()
end

-- Sends GEAR LIST ALL and calls `onList` when the whole list is read. `job`: the scrap or the restore that
-- asks (freshState). `known`: the gear to compare with, when it is not gearAudit.data.
function gearAudit.readList(onList, job, known)
  gearAudit.init() -- the data of before stays until this audit has something better
  local st = gearAudit.state
  st.phase, st.onList, st.job, st.known = "LISTING", onList, job, known
  gearAudit.setupListingTriggers()
  table.insert(st.timers, tempTimer(gearAudit.config.listTimeout, function()
    if gearAudit.state == st and st.phase == "LISTING" then
      gearAudit.fail("GEAR LIST ALL did not end in " .. gearAudit.config.listTimeout .. " seconds.")
    end
  end))
  send("GEAR LIST ALL", not job)
end

function gearAudit.setupListingTriggers()
  table.insert(gearAudit.state.triggers, tempRegexTrigger([[^.+$]], function() gearAudit.listLine(line) end))
end

--------------------------------------------------------------------------------
-- PROBING PHASE - Send GEAR PROBE for each item
--------------------------------------------------------------------------------

-- The answer: "<name>:", a rule, the description, the fields below, "Effects:", a rule, the effect
-- lines, a rule, an empty line and the links "[Equip] [Mark as junk]". A field we do not know (a tag?)
-- is kept: such a piece is never marked as junk.
local PROBE_FIELDS = {
  ["Set"] = true, ["Status"] = true, ["Slot"] = true, ["Rarity"] = true, ["Decay time"] = true,
  ["Restorations made"] = true, ["Transformations made"] = true, ["Tagged as"] = true,
}

-- Start the answer anew: what came until now was not the one we asked for.
local function freshAnswer(p)
  p.name, p.prev, p.effectRules, p.unknown, p.paging = nil, nil, nil, nil, nil
  p.fields, p.effects, p.shown = {}, {}, {}
end

function gearAudit.probeLine(ln)
  local p = gearAudit.state.probe
  if gearAudit.state.phase ~= "PROBING" or not p then return end

  if isPrompt and isPrompt() then
    if p.paging then p.paging = false
    elseif p.done then p.closed = true
    else freshAnswer(p) end
    return
  end
  if ln:match("^ID%s+Effect%s+Constraint%s+Slot%s+Set%s+Months") then
    gearAudit.fail("another gear list came while LEVI probed. Type no GEAR LIST during an audit.")
    return
  end
  if ln:find("^%[Type MORE") then p.paging = true; send("MORE", false); return end

  if p.done then -- the links, until the prompt. Any other line there is news (a tag?)
    if p.closed then return end
    p.shown[#p.shown + 1] = ln
    if p.gear then
      if not p.gear.links and ln:match("^%[.+%]%s*$") then p.gear.links = ln:match("^(.-)%s*$")
      else p.gear.unknownFields = ln end
    end
    return
  end

  if ln:match("^%-%-%-%-%-%-%-%-%-%-+%s*$") then
    if p.effectRules then
      p.effectRules = p.effectRules + 1
      if p.effectRules == 2 then gearAudit.finishProbe(p) end
    elseif not p.name then
      p.name = (p.prev or ""):match("^(.+):%s*$")
    end
    return
  end
  if p.effectRules then
    p.shown[#p.shown + 1] = ln
    local text = ln:match("^%s*(.-)%s*$")
    if p.effectRules == 1 and text ~= "" then table.insert(p.effects, text) end
    return
  end
  if not p.name then p.prev = ln; return end
  if ln:match("^Effects:%s*$") then p.effectRules = 0; return end
  local key, value = ln:match("^(%u[%a ]*):%s+(%S.-)%s*$")
  if key or next(p.fields) then p.shown[#p.shown + 1] = ln end
  if PROBE_FIELDS[key] then
    p.fields[key] = value
  elseif key or next(p.fields) then -- the fields stand together: any other line there is news
    p.unknown = ln
  end
end

-- The answer does not name the gear ID, so it must print what the list printed about this piece: all
-- of it. An answer that came late, one that the player asked for, or a block that is no probe does not.
-- A trinket has no set in the list ("none"), and its probe prints no Set line (5511 and 11866, 2026-12-15).
-- The months may be one less than in the list: an Achaean month can end between the list and the probe.
local function sameGear(row, got)
  for _, k in ipairs({ "slot", "rarity", "monthsMax", "worn" }) do
    if got[k] == nil or got[k] ~= row[k] then return false end
  end
  if got.monthsLeft == nil or (got.monthsLeft ~= row.monthsLeft and got.monthsLeft ~= row.monthsLeft - 1) then return false end
  if row.setCode == "none" then return got.setCode == nil or got.setCode == "none" end
  return got.setCode ~= nil and (got.setCode == row.setCode
    or (#row.setCode >= 10 and got.setCode:sub(1, #row.setCode) == row.setCode)) -- the column is 10 wide
end

-- "cauterise 24%" in the list: the 24 stands in the effect too.
local function sameNumber(row, effects)
  local n = row.listEffect:match("(%d+)%%?$")
  return n == nil or (" " .. table.concat(effects, " ") .. " "):find("%D" .. n .. "%D") ~= nil
end

local function nextProbeSoon(st)
  table.insert(st.timers, tempTimer(gearAudit.config.probeDelay, function() gearAudit.probeNext() end))
end

function gearAudit.finishProbe(p)
  local st, f = gearAudit.state, p.fields
  local left, max = (f["Decay time"] or ""):match("^(%d+)/(%d+)")
  local got = {
    slot = f["Slot"], rarity = f["Rarity"] and f["Rarity"]:lower(),
    monthsLeft = tonumber(left), monthsMax = tonumber(max),
    setCode = f["Set"] and f["Set"]:match("%(([%w_]+)%)$"),
  }
  if f["Status"] then got.worn = f["Status"]:match("^%a+") == "equipped" end

  if st.looked then -- an unread row: its answer is only shown
    if not (got.slot and got.rarity and left) then return freshAnswer(p) end
    p.done = true
    return nextProbeSoon(st)
  end

  local gear = st.staged[p.id]
  if not sameGear(gear, got) then return freshAnswer(p) end -- not ours: ours may still come
  p.done = true
  if not sameNumber(gear, p.effects) then
    gearAudit.probeMissed(p.id, true)
    return nextProbeSoon(st)
  end
  for k, v in pairs(got) do gear[k] = v end
  gear.name = p.name:gsub("%s*%(JUNK%)$", "") -- the junk tag stands behind the name (126, 2026-12-21)
  gear.tag = f["Tagged as"] and f["Tagged as"]:lower() or nil
  gear.restored = tonumber((f["Restorations made"] or ""):match("^(%d+)/%d+"))
  gear.set = f["Set"] and (f["Set"]:match("^(.-)%s*%([%w_]+%)$") or f["Set"]) or nil
  gear.status = f["Status"]
  gear.effects = p.effects
  gear.unknownFields = p.unknown
  p.gear = gear -- the links line comes after this
  st.missRun = 0
  nextProbeSoon(st)
end

-- No answer for this piece that we can trust. What an earlier audit knew about the same piece stays.
-- `answered`: it did answer, so this is no sign that the game is silent.
function gearAudit.probeMissed(id, answered)
  local st = gearAudit.state
  local gear, old = st.staged[id], gearAudit.data[id]
  if old and (old.listEffect == nil or old.listEffect == gear.listEffect) then
    for k, v in pairs(old) do
      if gear[k] == nil then gear[k] = v end
    end
  end
  gear.stale = true
  table.insert(st.misses, id)
  if answered then st.missRun = 0; return end
  st.missRun = st.missRun + 1
  if st.missRun >= gearAudit.config.maxMisses then
    gearAudit.fail(st.missRun .. " pieces in a row gave no good answer to GEAR PROBE (the last one is " .. id .. ").")
  end
end

function gearAudit.setupProbingTriggers()
  table.insert(gearAudit.state.triggers, tempRegexTrigger([[^.+$]], function() gearAudit.probeLine(line) end))
end

-- A list that we cannot read whole replaces nothing: the pieces on its unread rows would be lost. The
-- rows are shown word for word, and the probes of the first few, for the player to send to us.
local LOOK = 5
function gearAudit.failUnread()
  local st = gearAudit.state
  gearAudit.fail(#st.unread .. " row(s) of GEAR LIST ALL did not parse (junk or tagged gear?).")
  gearAudit.echo("Please send us these lines of the game:")
  showRaw(st.unread)
  for _, p in ipairs(st.looked or {}) do
    if p.done then showRaw(p.shown) end
  end
end

function gearAudit.transitionToProbing()
  local st = gearAudit.state
  if st.phase ~= "LISTING" then return end
  gearAudit.cleanup()  -- Clean up listing triggers

  if #st.unread > 0 then
    st.looked, st.probeQueue = {}, {}
    for _, ln in ipairs(st.unread) do
      local id = tonumber(ln:match("^%*?(%d+)%s"))
      if id and #st.probeQueue < LOOK then table.insert(st.probeQueue, id) end
    end
    if #st.probeQueue == 0 then return gearAudit.failUnread() end
  elseif #st.probeQueue == 0 then
    return gearAudit.fail("the game's list gave no gear that LEVI can read.")
  else
    gearAudit.echo("Found " .. #st.probeQueue .. " gear items. Starting probes...")
  end

  st.phase = "PROBING"
  gearAudit.setupProbingTriggers()
  gearAudit.probeNext()
end

function gearAudit.probeNext()
  local st = gearAudit.state
  if st.phase ~= "PROBING" then return end
  st.currentProbeIndex = st.currentProbeIndex + 1
  local index = st.currentProbeIndex
  local queue = st.probeQueue

  if index > #queue then
    if st.looked then gearAudit.failUnread() else gearAudit.complete() end
    return
  end

  local p = { id = queue[index] }
  freshAnswer(p)
  st.probe = p
  if st.looked then table.insert(st.looked, p) end

  -- Progress indicator every 10 items or at the end
  if index % 10 == 0 or index == #queue then
    gearAudit.echo("Probing... " .. index .. "/" .. #queue)
  end

  table.insert(st.timers, tempTimer(gearAudit.config.probeTimeout, function()
    if st.probe ~= p or p.done then return end
    p.done, p.closed = true, true
    if not st.looked then gearAudit.probeMissed(p.id) end
    gearAudit.probeNext()
  end))
  send("GEAR PROBE " .. p.id, false)
end

--------------------------------------------------------------------------------
-- COMPLETION
--------------------------------------------------------------------------------

function gearAudit.complete()
  local st = gearAudit.state
  if #st.misses >= #st.probeQueue then
    gearAudit.fail("no piece gave a good answer to GEAR PROBE.")
    return
  end
  gearAudit.cleanup()
  st.phase = "COMPLETE"

  gearAudit.data = st.staged
  gearAudit.audit = { complete = #st.misses == 0, misses = #st.misses }

  gearAudit.echo("Audit complete! Collected data for " .. gearAudit.tableSize(gearAudit.data) .. " gear items.")
  gearAudit.save()

  st.phase = "IDLE"
  gearAudit.display()

  if #st.misses > 0 then
    gearAudit.echo("<indian_red>No good GEAR PROBE answer<NavajoWhite> for " .. table.concat(st.misses, ", ")
      .. ", so <cyan>gearaudit scrap<NavajoWhite> is off. What LEVI knew about them stays. Type <cyan>gearaudit<NavajoWhite> again.")
  end
end

--------------------------------------------------------------------------------
-- MAIN COMMAND FUNCTIONS
--------------------------------------------------------------------------------

function gearAudit.start()
  if gearAudit.state.phase ~= "IDLE" then
    gearAudit.echo("An audit, a scrap or a restore is in progress. Use 'gearaudit stop' to cancel.")
    return
  end

  gearAudit.echo("Starting gear audit. Sending GEAR LIST ALL...")
  gearAudit.readList(gearAudit.transitionToProbing)
end

function gearAudit.stop()
  if gearAudit.state.phase == "IDLE" then
    gearAudit.echo("No audit, scrap or restore in progress.")
    return
  end
  gearAudit.fail("you stopped it.")
end

--------------------------------------------------------------------------------
-- DISPLAY FUNCTIONS
--------------------------------------------------------------------------------

local function slotIndex(slot)
  for i, s in ipairs(SLOT_ORDER) do
    if s == slot then return i end
  end
  return 99
end

-- The pieces that a filter lets through. Plain text search, so a "(" in the word is no pattern.
local function filtered(filter)
  local items = {}
  for _, gear in pairs(gearAudit.data) do
    local include = true

    if filter.set then
      include = gear.set ~= nil and gear.set:lower():find(filter.set:lower(), 1, true) ~= nil
    end

    if include and filter.slot then
      include = gear.slot ~= nil and gear.slot:lower() == filter.slot:lower()
    end

    if include and filter.effect then
      local hasEffect = false
      for _, eff in ipairs(gear.effects or {}) do
        if eff:lower():find(filter.effect:lower(), 1, true) then
          hasEffect = true
          break
        end
      end
      include = hasEffect
    end

    if include then items[#items + 1] = gear end
  end
  return items
end

local function filterText(filter)
  if filter.set then return "set '" .. safe(filter.set, 24) .. "'" end
  if filter.slot then return "slot '" .. safe(filter.slot, 24) .. "'" end
  if filter.effect then return "effect '" .. safe(filter.effect, 24) .. "'" end
  return nil
end

-- The list: one block per set (the pieces of a set belong together), the pieces of a block in slot
-- order and the best first. Columns: worn mark, ID, SLOT, RAR, MONTHS (left/max), SCORE, EFFECT.
function gearAudit.display(filter)
  filter = filter or {}
  local known = gearAudit.tableSize(gearAudit.data)
  local items = filtered(filter)

  if #items == 0 then
    if known == 0 then
      gearAudit.echo("No gear items to display. Run 'gearaudit' to collect data or 'gearaudit load' to load saved data.")
    else
      gearAudit.echo("GEAR LIST -- no piece matches " .. (filterText(filter) or "that") .. " (<white>" .. known
        .. "<NavajoWhite> in the audit)")
    end
    return
  end

  -- Blocks and rows
  local groups, order = {}, {}
  local counts, worn = {}, 0
  for _, gear in ipairs(items) do
    local noSet = (gear.slot == "trinket") or not gear.set
    local label = (gear.slot == "trinket") and "Trinkets (no set)" or (gear.set or "Unknown set")
    local grp = groups[label]
    if not grp then
      grp = { label = label, rows = {}, last = noSet }
      groups[label] = grp
      order[#order + 1] = grp
    end
    local effect, raw = gearAudit.briefEffect(gear)
    local score = gearAudit.calculateScore(gearAudit.scoreGear(gear))
    local rar = rarityCode(gear.rarity)
    grp.rows[#grp.rows + 1] = {
      id = tostring(gear.id or 0), slot = safe(gear.slot or "?"), rar = rar, worn = gear.worn and true or false, junk = gear.junk,
      months = tostring(gear.monthsLeft or "?") .. "/" .. tostring(gear.monthsMax or "?"),
      score = scoreText(gear, score), sv = score, effect = effect, raw = raw,
    }
    counts[gear.slot or "?"] = (counts[gear.slot or "?"] or 0) + 1
    if gear.worn then worn = worn + 1 end
  end
  table.sort(order, function(a, b)
    if a.last ~= b.last then return not a.last end
    return a.label:lower() < b.label:lower()
  end)
  local idW, slotW, rarW, monW = 2, 4, 3, 6
  for _, grp in ipairs(order) do
    table.sort(grp.rows, function(a, b)
      local ia, ib = slotIndex(a.slot), slotIndex(b.slot)
      if ia ~= ib then return ia < ib end
      if a.slot ~= b.slot then return a.slot < b.slot end
      if a.sv ~= b.sv then return a.sv > b.sv end
      return (tonumber(a.id) or 0) < (tonumber(b.id) or 0)
    end)
    for _, r in ipairs(grp.rows) do
      idW, slotW = math.max(idW, #r.id), math.max(slotW, #r.slot)
      rarW, monW = math.max(rarW, #r.rar), math.max(monW, #r.months)
    end
  end

  -- Headline, and the slot counts
  local what = filterText(filter)
  gearAudit.echo("GEAR LIST -- " .. (what and (what .. ": <white>" .. #items .. "<NavajoWhite> of <white>" .. known .. "<NavajoWhite> pieces")
    or ("<white>" .. #items .. "<NavajoWhite> pieces in <white>" .. #order .. "<NavajoWhite> block" .. (#order == 1 and "" or "s")))
    .. (worn > 0 and (", <white>" .. worn .. "<NavajoWhite> worn") or ""))
  local slotParts = {}
  for _, slot in ipairs(sortedSlots(counts)) do slotParts[#slotParts + 1] = slot .. " <white>" .. counts[slot] .. "<grey>" end
  cecho("\n<grey>" .. table.concat(slotParts, "   "))
  rule()
  cecho("\n<grey> " .. padL("ID", idW) .. "  " .. padR("SLOT", slotW) .. "  " .. padR("RAR", rarW) .. "  " .. padL("MONTHS", monW)
    .. "  " .. padL("SCORE", 5) .. "   EFFECT")

  for _, grp in ipairs(order) do
    cecho("\n\n<grey>" .. safe(grp.label):upper() .. " <white>" .. #grp.rows)
    for _, r in ipairs(grp.rows) do
      local lead, leadLen = build({
        { r.worn and "*" or r.junk and "j" or " ", r.worn and "green" or "grey" },
        { padL(r.id, idW) .. "  " .. padR(r.slot, slotW) .. "  ", "white" },
        { padR(r.rar, rarW), rarityColour(r.rar) },
        { "  " .. padL(r.months, monW) .. "  " .. padL(r.score, 5) .. " ", "white" },
      })
      effectRows(lead, leadLen, r.effect, r.raw)
    end
  end
  rule()
  footer({ "* worn", "j junk tag", "? the game's own words, no short form yet", "- no points LEVI can read", "MONTHS left/max" },
    { "gearaudit detail ID", "gearaudit set NAME", "gearaudit slot SLOT", "gearaudit effect WORD", "gearaudit bis" })
end

function gearAudit.showBySet(setName)
  gearAudit.display({set = setName})
end

function gearAudit.showBySlot(slotName)
  gearAudit.display({slot = slotName})
end

function gearAudit.showByEffect(keyword)
  gearAudit.display({effect = keyword})
end

-- Show detailed info for a specific gear ID: the facts, the short form, and the game's own sentences
-- in full (the one place where nothing is shortened).
function gearAudit.showDetail(gearId)
  local id = tonumber(gearId)
  if not id then
    gearAudit.echo("Invalid gear ID: " .. safe(gearId))
    return
  end

  local gear = gearAudit.data[id]
  if not gear then
    gearAudit.echo("Gear ID " .. id .. " not found in audit data.")
    return
  end

  local function field(label, value) cecho("\n<grey>  " .. padR(label, 10) .. "<white>" .. value) end
  local effect, raw = gearAudit.briefEffect(gear)
  local score = gearAudit.calculateScore(gearAudit.scoreGear(gear))

  gearAudit.echo("DETAIL -- <white>" .. id .. "<NavajoWhite> " .. safe(gear.name or "Unknown"))
  rule()
  field("set", safe(setNameOf(gear)))
  field("slot", safe(gear.slot or "Unknown") .. "   <grey>rarity <white>" .. safe(gear.rarity or "?"))
  field("months", tostring(gear.monthsLeft or "?") .. " left of " .. tostring(gear.monthsMax or "?"))
  local tag = gear.junk and "junk" or gear.tag
  field("status", safe(gear.status or (gear.worn and "equipped") or "Unknown") .. (gear.worn and "   <green>WORN" or "")
    .. (tag and ("   <grey>tag <white>" .. safe(tag)) or ""))
  field("list", safe(gear.listEffect or "?") .. "   <grey>constraint <white>" .. safe(gear.constraint or "none"))
  do -- the short form may be the game's whole sentence: wrap it under its column
    local lines = gearAudit.wrapText(effect, math.max(gearAudit.viewWidth() - 14, gearAudit.config.display.minEffects))
    field("short", (raw and "<gold>?<white> " or "") .. lines[1])
    for i = 2, #lines do cecho("\n<white>" .. string.rep(" ", 14) .. lines[i]) end
  end
  field("score", scoreText(gear, score) .. "   <grey>(<cyan>gearaudit score " .. id .. "<grey> for the sum)")

  cecho("\n<grey>THE GAME'S WORDS")
  if gear.effects and #gear.effects > 0 then
    for _, eff in ipairs(gear.effects) do
      local lines = gearAudit.wrapText(eff, gearAudit.viewWidth() - 4)
      for i, l in ipairs(lines) do
        cecho("\n<white>" .. (i == 1 and "  - " or "    ") .. l)
      end
    end
  else
    cecho("\n<grey>  (no effect recorded: the probe did not answer for this piece)")
  end
  footer(nil, { "gearaudit score " .. id, "gearaudit show", "gearaudit bis" })
end

--------------------------------------------------------------------------------
-- HELP
--------------------------------------------------------------------------------

function gearAudit.help()
  local cmds = {
    { "COLLECT" },
    { "gearaudit",              "start a new audit (GEAR LIST ALL, then GEAR PROBE of each piece)" },
    { "gearaudit stop",         "stop the audit, the scrap or the restore that runs" },
    { "gearaudit status",       "phase, pieces and probe progress" },
    { "gearaudit save",         "save the audit to disk" },
    { "gearaudit load",         "load the saved audit" },
    { "gearaudit clear",        "forget this session's audit (the saved one stays)" },
    { "LOOK" },
    { "gearaudit show",         "every piece, by set" },
    { "gearaudit set NAME",     "only the pieces of a set (part of its name is enough)" },
    { "gearaudit slot SLOT",    "only one slot: head, chest, hands, feet, trinket" },
    { "gearaudit effect WORD",  "only pieces whose effect has the word" },
    { "gearaudit detail ID",    "one piece: the facts and the game's own sentences" },
    { "DECIDE" },
    { "gearaudit bis",          "best piece per set and slot for PvE bashing" },
    { "gearaudit bis SLOT",     "the same for one slot" },
    { "gearaudit cat",          "best pieces per slot for damage, rage, defence and the rest" },
    { "gearaudit score ID",     "the points of one piece, stat by stat" },
    { "SCRAP AND RESTORE (each needs an audit of this session)" },
    { "gearaudit scrap",        "show what would go: all but the best of each set, slot and category" },
    { "gearaudit scrap go",     "scrap them for ephemera, after LEVI has checked each piece with the game" },
    { "gearaudit scrap SET [go]", "the same for one set; go waits while a piece outside it has the junk tag" },
    { "gearaudit scrap go tagged", "also the pieces under the junk tag that LEVI would keep (without go: only show)" },
    { "gearaudit restore",      "show the gear that you wear, its months left and the price" },
    { "gearaudit restore go",   "restore it one by one, the fewest months first, while the ephemera lasts" },
  }
  gearAudit.echo("HELP -- the gear audit")
  rule()
  for _, c in ipairs(cmds) do
    if c[2] then
      cecho("\n  <cyan>" .. padR(c[1], 26) .. "<grey>" .. c[2])
    else
      cecho("\n<grey>" .. c[1])
    end
  end
  cecho("\n")
end

--------------------------------------------------------------------------------
-- COMMAND HANDLER
--------------------------------------------------------------------------------

function gearAudit.command(args)
  args = args or ""
  local cmd, rest = args:match("^(%S+)%s*(.*)$")
  cmd = (cmd or ""):lower()

  if cmd == "" or cmd == "start" then
    gearAudit.start()
  elseif cmd == "stop" or cmd == "cancel" then
    gearAudit.stop()
  elseif cmd == "show" or cmd == "display" or cmd == "list" then
    gearAudit.display()
  elseif cmd == "detail" or cmd == "info" then
    if rest and rest ~= "" then
      gearAudit.showDetail(rest)
    else
      gearAudit.echo("Usage: gearaudit detail <gear_id>")
    end
  elseif cmd == "set" then
    if rest and rest ~= "" then
      gearAudit.showBySet(rest)
    else
      gearAudit.echo("Usage: gearaudit set <set_name>")
    end
  elseif cmd == "slot" then
    if rest and rest ~= "" then
      gearAudit.showBySlot(rest)
    else
      gearAudit.echo("Usage: gearaudit slot <slot_name>")
    end
  elseif cmd == "effect" or cmd == "effects" then
    if rest and rest ~= "" then
      gearAudit.showByEffect(rest)
    else
      gearAudit.echo("Usage: gearaudit effect <keyword>")
    end
  elseif cmd == "save" then
    gearAudit.save()
  elseif cmd == "load" then
    gearAudit.load()
  elseif cmd == "status" then
    gearAudit.status()
  elseif cmd == "cat" or cmd == "categories" then
    gearAudit.showBisByCategory(rest ~= "" and tonumber(rest) or nil)
  elseif cmd == "bis" then
    gearAudit.displayBis(rest ~= "" and rest or nil)
  elseif cmd == "score" then
    if rest and rest ~= "" then
      gearAudit.displayScore(rest)
    else
      gearAudit.echo("Usage: gearaudit score <gear_id>")
    end
  elseif cmd == "scrap" then
    local set, said = rest:match("^(.-)%s*$"), {} -- the last words: go, tagged, go tagged
    while true do
      local before, word = set:match("^(.-)(%S+)$")
      word = word and word:lower()
      if (word ~= "go" and word ~= "tagged") or said[word] then break end
      said[word], set = true, before:match("^(.-)%s*$")
    end
    gearAudit.displayScrap(set ~= "" and set or nil, said.go == true, said.tagged == true)
  elseif cmd == "restore" then
    local word = rest:lower():match("^(.-)%s*$")
    if word == "" or word == "go" then
      gearAudit.displayRestore(word == "go")
    else
      gearAudit.echo("Usage: gearaudit restore, or gearaudit restore go. It takes the gear that you wear.")
    end
  elseif cmd == "clear" then
    if whileRunning() then return end
    gearAudit.data = {}
    gearAudit.audit = nil
    gearAudit.echo("Cleared the gear audit data of this session. The saved audit stays; 'gearaudit load' reads it.")
  elseif cmd == "help" or cmd == "?" then
    gearAudit.help()
  else
    gearAudit.echo("Unknown command: " .. cmd)
    gearAudit.help()
  end
end

--------------------------------------------------------------------------------
-- EVENT HANDLERS
--------------------------------------------------------------------------------

gearAudit.handlers = gearAudit.handlers or {}
local function onEvent(event, f)
  if gearAudit.handlers[event] and killAnonymousEventHandler then pcall(killAnonymousEventHandler, gearAudit.handlers[event]) end
  gearAudit.handlers[event] = registerAnonymousEventHandler(event, f)
end

-- A disconnect ends the session, and an audit that was running
onEvent("sysDisconnectionEvent", function()
  if gearAudit.state.phase ~= "IDLE" then gearAudit.fail("disconnected.", true) end
  gearAudit.audit = nil
end)

-- Optional: Load on system init, from the file or from the profile backup
onEvent("ataxia system loaded", function()
  local separator = package.config:sub(1, 1)
  local filepath = getMudletHomeDir() .. separator .. gearAudit.config.saveFile
  if io.exists(filepath) or (_ataxia_backup and _ataxia_backup.gearaudit) then
    gearAudit.load()
    gearAudit.markTowerFloor()
  end
end)
-- A package reload keeps the data and fires no login.
gearAudit.markTowerFloor()

if cutShort then
  if cutJob and not pcall(cutJob.onFail, "the scripts were loaded again.") then -- a job of another version
    gearAudit.echo("A scrap or a restore was running. Look at <cyan>GEAR LIST ALL<NavajoWhite>: a piece may have the junk tag from LEVI.")
  end
  gearAudit.echo("The scripts were loaded again, so " .. (cutJob and "LEVI needs a new audit" or "the gear audit stopped")
    .. ". Type <cyan>gearaudit<NavajoWhite> again.")
end

--------------------------------------------------------------------------------
-- ALIAS SETUP NOTE
--------------------------------------------------------------------------------
-- To use this system, create a Mudlet alias:
--   Pattern: ^gearaudit\s*(.*)$
--   Script:  gearAudit.command(matches[2])
--
-- Or manually call: gearAudit.command("start"), gearAudit.command("show"), etc.
--------------------------------------------------------------------------------
