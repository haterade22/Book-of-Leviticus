--[[mudlet
type: script
name: Traits
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- OUR TRAITS, from TRAIT LIST KNOWN (v4.7.456). The user (2026-10-27): "We shouldn't be using assess
-- or contemplate unless we have the trait Health Inspector or Mind Warden. We can do Trait List
-- Known". Without HEALTH INSPECTOR an ASSESS costs balance, and without MIND WARDEN a CONTEMPLATE
-- costs it too; the group log of that day has an ASSESS where a combo should have been.
--
-- The game's list, as the user pasted it (one row per trait, the racial one first):
--   ----------------------------------------------------------------------
--   Racial:   Child of Ceylon
--   Level 20: Nimble
--   ...
--   Level 100: Clean freak
--   ----------------------------------------------------------------------
-- Trigger 792 reads the `Racial:` row: it starts a fresh list and opens a short window. Trigger 793
-- reads each `Level N:` row, only inside that window, so a "Level 20:" row of any other output is
-- never taken for a trait. The list is SAVED (ataxia.settings.traits), so one reading lasts; login
-- asks for it only while none is saved, and the `traits` alias reads it again.
--
-- An UNKNOWN list answers "no" for every trait: the user's rule is to assess only WITH the trait.

ataxia = ataxia or {}
ataxia.settings = ataxia.settings or {}
ataxiaTemp = ataxiaTemp or {}

local WINDOW = 3  -- seconds after the Racial row in which Level rows are read
local QUIET = 0.5 -- seconds without a row: the list is complete

local function norm(s)
  return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower())
end

-- What an empty slot looks like in the list is not known; CLASS LIST writes "(Empty)". Such a row is no trait.
local NO_TRAIT = { empty = true, none = true, unset = true, unused = true, available = true, free = true, ["not selected"] = true, ["not set"] = true }
local function isTrait(name) return name:find("^%a") ~= nil and not NO_TRAIT[name] end

-- true / false; false when the list was never read.
function ataxia_hasTrait(name)
  local t = ataxia.settings.traits
  local list = type(t) == "table" and t.list
  if type(list) ~= "table" then return false end
  -- Each class has its own set (HELP 4.4.6): a list of another class says nothing, until the new one is read (060, T.onClass).
  local cls = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  if t.class and cls and t.class ~= cls then return false end
  return list[norm(name)] == true
end

function ataxia_traitsKnown()
  local t = ataxia.settings.traits
  return type(t) == "table" and type(t.list) == "table"
end

-- ASSESS is free only with Health Inspector, CONTEMPLATE only with Mind Warden.
function ataxia_assessFree() return ataxia_hasTrait("health inspector") end
function ataxia_contemplateFree() return ataxia_hasTrait("mind warden") end

-- Trigger 792: "Racial:   Child of Ceylon".
function ataxia_traitRacial(name)
  local old = ataxiaTemp.traitRead
  if type(old) == "table" and old.timer and killTimer then killTimer(old.timer) end
  ataxiaTemp.traitRead = { at = (getEpoch and getEpoch()) or 0, list = {}, slots = {} }
  ataxiaTemp.traitRead.list[norm(name)] = true
  ataxia_traitCommit()
end

-- Trigger 793: "Level 20: Nimble". Ignored outside the window a Racial row opens. `level` = the slot, for a reset that fills them again (060).
function ataxia_traitLevel(name, level)
  local r = ataxiaTemp.traitRead
  local nowT = (getEpoch and getEpoch()) or 0
  if type(r) ~= "table" or nowT - (r.at or 0) > WINDOW then return end
  if isTrait(norm(name)) then
    r.list[norm(name)] = true
    if tonumber(level) then r.slots[tonumber(level)] = norm(name) end
  end
  ataxia_traitCommit()
end

-- The rows read so far count at once. The disk gets the list ONCE, QUIET seconds after the last row,
-- and one line then says what the offenses will do. The rows arrive in one burst with no end marker we
-- can rely on (the closing dashes are the same as the opening ones), so each row moves the timer. Until
-- v4.7.596 each row saved the whole profile (misc_scripts/033 has the incident).
local function listDone()
  if ataxia_saveSettings then ataxia_saveSettings(false) end
  ataxia_traitReport()
  if traitPlans and traitPlans.onList then traitPlans.onList() end
end

function ataxia_traitCommit()
  local r = ataxiaTemp.traitRead
  if type(r) ~= "table" then return end
  local list, slots = {}, {}
  for k, v in pairs(r.list) do list[k] = v end
  for k, v in pairs(r.slots or {}) do slots[k] = v end
  local cls = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  ataxia.settings.traits = { list = list, slots = slots, class = cls, at = r.at }
  if not tempTimer then return listDone() end
  if r.timer and killTimer then killTimer(r.timer) end
  r.timer = tempTimer(QUIET, function()
    r.timer = nil
    listDone()
  end)
end

-- What the offenses do with the traits we have.
function ataxia_traitReport()
  if not ataxiaEcho then return end
  if not ataxia_traitsKnown() then
    ataxiaEcho("Traits not read yet: ASSESS and CONTEMPLATE stay off. Read them: traits")
    return
  end
  ataxiaEcho("Traits: ASSESS " .. (ataxia_assessFree() and "<green>free (Health Inspector)"
      or "<red>costs balance -- not sent") .. "<reset>, CONTEMPLATE "
    .. (ataxia_contemplateFree() and "<green>free (Mind Warden)" or "<red>costs balance -- not sent")
    .. "<reset>.")
end

-- Trigger 812: "You have no free trait slots." (v4.7.665, 2026-12-14). Every slot is taken, so a TRAIT SELECT
-- is refused; an armour swap sent 8 of them and got 8 refusals. A refusal blocks the swap's trait selects for
-- TRAIT_BLOCK_FOR seconds, then it lapses (review of e344efa7): a TRAIT RESET or a level that adds a slot frees
-- one, and neither has a line we have captured to hook, so a time bound caps a wrong block at one window. At
-- most one burst of refusals per window instead of one per swap. The `traits` alias clears it at once.
local TRAIT_BLOCK_FOR = 900

local function epoch() return (getEpoch and getEpoch()) or os.time() end

function ataxia_traitNoSlots()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.traitSlotsFull = epoch()
end

function ataxia_traitSlotsFull()
  local at = ataxiaTemp and tonumber(ataxiaTemp.traitSlotsFull)
  if not at then return false end
  if epoch() - at >= TRAIT_BLOCK_FOR then
    ataxiaTemp.traitSlotsFull = nil
    return false
  end
  return true
end

-- The `traits` alias: read the list again (bare), show what is saved (`traits show`), or a command of the trait plans (060).
function ataxia_traitCommand(arg)
  if arg == "show" then return ataxia_traitReport() end
  if arg and arg ~= "" and traitPlans and traitPlans.command then return traitPlans.command(arg) end
  if ataxiaTemp then ataxiaTemp.traitSlotsFull = nil end -- a new reading: the armour swap may try its trait selects again
  send("trait list known", false)
end

-- Login (login/001): ask at every login (v4.7.797). Until then it asked only while nothing was saved, so a Health Inspector that we gave
-- up later stayed "ours", and each ASSESS then cost balance (the maintainer, 2026-12-21: no ASSESS without the trait).
function ataxia_traitLogin()
  if tempTimer then
    tempTimer(18, function() send("trait list known", false) end)
  end
end

-- ---------------------------------------------------------------------------------------------
-- The per-hit limb call to the party (limb/004: "Hit Sadey left arm for 9.2%."), v4.7.456.
-- ataxia.settings.relayLimbHits: true / false, set by `relaylimbs on|off`. Unset, it is OFF for a
-- Monk (a Shikudo combo sent three a round, and nothing in a group reads a monk's limb numbers)
-- and ON for every other class, as it always was. It sits here, beside the other "what the package
-- says and sends for you" switch, rather than in a file of its own.
-- ---------------------------------------------------------------------------------------------
function ataxia_relayLimbHits()
  local s = ataxia.settings.relayLimbHits
  if s ~= nil then return s and true or false end
  return not (ataxia_isClass and ataxia_isClass("monk"))
end

function ataxia_relayLimbsCommand(arg)
  if arg == "on" then
    ataxia.settings.relayLimbHits = true
  elseif arg == "off" then
    ataxia.settings.relayLimbHits = false
  end
  if (arg == "on" or arg == "off") and ataxia_saveSettings then ataxia_saveSettings(false) end
  if ataxiaEcho then
    ataxiaEcho("Party limb-hit calls: " .. (ataxia_relayLimbHits() and "<green>ON" or "<red>OFF")
      .. "<reset>" .. (ataxia.settings.relayLimbHits == nil and " (the default for this class)" or "")
      .. ". Change it: relaylimbs on | relaylimbs off")
  end
end

-- ---------------------------------------------------------------------------------------------
-- THE TRAIT GATE FOR EVERY CLASS (v4.7.456). The user: "We should implement all classes for the
-- assess and contemplate trait gate." About 70 files build ASSESS or CONTEMPLATE into their rounds
-- as literal text ("...;assess " .. target .. ";contemplate " .. target), so the gate sits where
-- every command leaves the package: `send` is wrapped once, and the wrapper removes each command
-- of the form `assess <word>` or `contemplate <word>` whose trait we lack. `sendAll` and the
-- `[[send(...)]]` strings of tempTimer call the global `send`, so they pass through it too.
--
--   "queue addclear free wield x;combo T a b c;assess T"  -> "queue addclear free wield x;combo T a b c"
--   "queue addclear free assess T;combo T a b c"          -> "queue addclear free combo T a b c"
--   "assess T"                                            -> nothing is sent
--
-- Only a WHOLE command of two words is removed, so "boon contemplate <name>" (Mnemosyne, no trait
-- needed) and any longer command are untouched. Commands are split on our separator
-- (ataxia.settings.separator) and on ";", the one many offenses write literally. A command typed
-- in the input line never passes through `send`, and the `assess` alias (004_ASSESS) sends with
-- `ataxia_rawSend`, so asking by hand still works.
-- ---------------------------------------------------------------------------------------------

local function gated(segment)
  local verb = segment:lower():match("^%s*(%a+)%s+%S+%s*$")
  if verb == "assess" then return not ataxia_assessFree() end
  if verb == "contemplate" then return not ataxia_contemplateFree() end
  return false
end

-- Split `s` on any of `seps` (longest first). Returns { { sep = <the separator before>, text } }.
local function split(s, seps)
  local out, pos, sepBefore = {}, 1, ""
  while true do
    local at, len
    for _, sp in ipairs(seps) do
      local i = s:find(sp, pos, true)
      if i and (not at or i < at or (i == at and #sp > len)) then at, len = i, #sp end
    end
    if not at then
      out[#out + 1] = { sep = sepBefore, text = s:sub(pos) }
      return out
    end
    out[#out + 1] = { sep = sepBefore, text = s:sub(pos, at - 1) }
    sepBefore = s:sub(at, at + len - 1)
    pos = at + len
  end
end

-- The parts of a command line: our separator, and the ";" that many offenses write literally.
function ataxia_splitCommands(s, sep)
  local seps = { sep }
  if sep ~= ";" then seps[2] = ";" end
  table.sort(seps, function(a, b) return #a > #b end)
  return split(s, seps)
end

-- The command with its gated parts removed; "" when nothing is left.
function ataxia_traitFilter(cmd)
  if type(cmd) ~= "string" then return cmd end
  local low = cmd:lower()
  if not (low:find("assess", 1, true) or low:find("contemplate", 1, true)) then return cmd end
  local prefix, rest = cmd:match("^(%s*[Qq][Uu][Ee][Uu][Ee]%s+%a+%s+%a+%s+)(.*)$")
  if not prefix then prefix, rest = "", cmd end
  local sep = (ataxia.settings and ataxia.settings.separator) or ";"
  local kept, dropped = {}, false
  for _, part in ipairs(ataxia_splitCommands(rest, sep)) do
    if gated(part.text) then
      dropped = true
    else
      kept[#kept + 1] = part
    end
  end
  if not dropped then return cmd end
  local out = {}
  for i, part in ipairs(kept) do
    out[#out + 1] = (i > 1 and part.sep or "") .. part.text
  end
  local body = table.concat(out)
  if body:match("^%s*$") then return "" end
  if not ataxiaTemp.traitGateSaid and ataxiaEcho then
    ataxiaTemp.traitGateSaid = true
    ataxiaEcho("ASSESS / CONTEMPLATE left out of our rounds: no Health Inspector / Mind Warden trait "
      .. "(traits show). Once a session.")
  end
  return prefix .. body
end

-- The wrapper. `ataxia_rawSend` keeps Mudlet's own send across reloads, because a SYSUPDATE re-runs
-- this file and the original must never be lost. A reload installs a new wrapper around that
-- original, not around the old wrapper. Before, the guard kept the old wrapper, so a change to this
-- function reached the game only after a restart.
-- The decision log's hook (misc_scripts/034): what went out, or which filter dropped it, for the
-- frame that is open. Every command passes here, so it is one read while no frame is open (the log
-- is off, or no system is deciding), never changes `out`, and runs in pcall: a fault in the log
-- can never stop a send.
local function whyHook(fn, a, b, c)
  local t = ataxiaTemp
  local w = t and t.why
  if not (w and w.nOpen and w.nOpen > 0) then return end
  local W = ataxiaWhy
  local f = W and W[fn]
  if type(f) == "function" then pcall(f, a, b, c) end
end

-- Every drop of the wrapper ends here. A dropped round takes combatQueue's filler mark with it (ataxia/003, rawFillerAt), or the
-- next `queue addclear` of another system gets the filler. Another dropped line (an ASSESS) leaves the mark: its round still comes.
local function dropped(by, why, cmd)
  if ataxiaTemp and type(cmd) == "string" and cmd:lower():find("^%s*queue%s+addclear") then ataxiaTemp.rawFillerAt = nil end
  whyHook("onDropped", by, why, cmd)
  return true
end

if type(send) == "function" then
  if not ataxia_sendWrapped then ataxia_rawSend = send end
  send = function(cmd, ...)
    local out = ataxia_traitFilter(cmd)
    if out == "" then
      return dropped("trait filter", "only ASSESS / CONTEMPLATE, and no trait for them", cmd)
    end
    -- No speech while we stutter with a Jester on us (algedonic_defense_1.0/003, v4.7.562).
    if ataxia_silenceFilter then out = ataxia_silenceFilter(out) end
    if out == "" then
      return dropped("silence", "stuttering against a Jester: LIBERATE counts every word", cmd)
    end
    -- The leave key's hold (misc_scripts/055): while `pvpleave` waits, each piece of the line is judged: attacks and clears
    -- stay, cures go without their clear, a typed movement replaces the order. Before the shield hold: leaving outranks it.
    if ataxiaLeave and ataxiaLeave.filter then out = ataxiaLeave.filter(out) end
    if out == "" then
      return dropped("leave hold", "pvpleave waits in the queue", cmd)
    end
    -- The prone shield hold (ataxia/003, v4.7.524): while a stand and a shield wait in the queue, a
    -- round that would clear them is dropped here, the one place every offence's line passes.
    if ataxia_proneShieldFilter then out = ataxia_proneShieldFilter(out) end
    if out == "" then
      return dropped("prone-shield hold", "a stand and a shield wait in the queue", cmd)
    end
    -- The press that raised combatQueue's cheese shield queues no attack: it would drop the shield (ataxia/003, issue #181).
    if ataxia_cheeseShieldFilter then out = ataxia_cheeseShieldFilter(out) end
    if out == "" then
      return dropped("cheese shield", "the shield went up in this press, and our attack would drop it", cmd)
    end
    -- Round delivery (ataxia/003). With the flag off, this returns `out` unchanged.
    if ataxia_roundDeliver then out = ataxia_roundDeliver(out) end
    if out == "" then
      return dropped("round delivery", "a slowed round went out inside its gap", cmd)
    end
    -- A repeated round (ataxia/003, v4.7.700): the same round already waits in the game's queue, off balance.
    if ataxia_roundRepeat then
      local skip, why = ataxia_roundRepeat(out)
      if skip then
        return dropped("repeat round", why, cmd)
      end
    end
    -- The bash alias (ataxia/003, stage A): a line that empties the queue deletes a queued `lvbash`, so
    -- the next rebuild queues it again. With its flag off there is no state and this returns at once.
    if ataxiaBasher_bashSendSeen then ataxiaBasher_bashSendSeen(out) end
    -- A Bard's song that waits in `free` (basher/002): gone with a line that empties that queue, or no longer alone in it.
    if ataxiaBasher_bardSongSeen then ataxiaBasher_bardSongSeen(out) end
    -- A line that wipes the whole queue also wipes a queued standing shield (2026-12-04): the stamp that
    -- holds the DIAGNOSE senders for it (basher/001 ataxiaBasher_queueOwnedWhy) goes with it.
    local T = ataxiaTemp
    if T and T.shieldQueuedAt and type(out) == "string" then
      local low = out:lower()
      if (low:find("^%s*queue%s+addclearfull%s") or low:find("^%s*cq%s+all") or low:find("^%s*clearqueue%s+all"))
        and not low:find("touch shield", 1, true) then
        T.shieldQueuedAt = nil
      end
    end
    whyHook("onSent", out)
    -- Every line that really leaves counts here, so a caller can tell a sent line from a dropped one (the Bard's
    -- ENDBRINGER hold starts only on a sent recital, bard.sendCounted in bard/001).
    if T then T.sendSerial = (T.sendSerial or 0) + 1 end
    return ataxia_rawSend(out, ...)
  end
  ataxia_sendWrapped = true
end
