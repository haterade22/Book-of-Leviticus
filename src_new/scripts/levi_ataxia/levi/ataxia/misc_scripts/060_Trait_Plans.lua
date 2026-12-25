--[[mudlet
type: script
name: Trait Plans
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Misc. Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- THE RIGHT TRAITS FOR THE CLASS AND FOR WHAT WE DO (v4.7.827). The maintainer, 2026-12-22: "I want a system that changes my traits
-- based on what I am doing and what class needs what, automatically. We have the artefact to reset traits."
-- The facts (kb/mechanics/traits.md; kb/raw/live/2026-12-22_traits.txt):
--   * CLASS SWITCH changes the traits with the class (HELP 4.4.6), so only the ACTIVITY in one class needs a reset;
--   * a reset clears every slot, and the Grimoire of Hasty Adaptation gives one in 2 hours. So never for a short stop:
--     hunting traits at `gowade`, PvP traits after a fight with a player, when it is quiet. Leaving the tower alone changes nothing:
--     the next wade would then have to start without Lucky;
--   * three major traits, and they exclude each other: Nimble / Quick-witted, Lucky / Aim to kill, one of the four stats and two bodies.
-- The minor traits go back exactly as they were (ataxia.settings.traits.slots, misc_scripts/031). They are SAVED before the reset
-- (cfg().pending[class]) and forgotten only when every slot is full again: a lost link, a late reset or a class change in the middle would
-- otherwise leave nine empty slots and nobody who knows what was in them. `traits go` then fills them without a reset.
-- `traits plan`, `traits go [hunt|pvp]`, `traits set <hunt|pvp> <a>, <b>, <c>`, `traits auto on|off`,
-- `traits cooldown <hours>`.
-- The lines of a reset are not captured yet: the first one is typed by the player, and `auto` works from the first one that is proven.
traitPlans = traitPlans or {}
local T = traitPlans

T.RESET_SECS = 2 * 3600    -- the grimoire (ARTSEARCH, 2026-12-22)
T.QUIET_HAND, T.QUIET_AUTO = 10, 60 -- s without a blow, by us or at us
T.ANSWER = 2               -- s for the answer to TRAIT LIST KNOWN, or to the grimoire
T.LATE = 5                 -- s until the second look, when the list still shows the old traits: the reset can come late
T.LOOK_AGAIN = 60          -- s after NOT RESET until the list is read once more by itself
T.REFUSED_FOR = 600        -- s after NOT RESET in which a full list is no proof that the reset will not come any more
T.WAIT_PVP, T.WAIT_EVERY = 1200, 30 -- s after a fight in which we look for the quiet moment, and how often
T.BEFORE = { [20] = 1, [50] = 2, [80] = 3 } -- level slot -> place in a set
T.LEVELS = { 20, 30, 40, 50, 60, 70, 80, 90, 100 }

-- The groups of traits that exclude each other (TRAIT INFO). `free` = no conflict.
local GROUP = { nimble = "speed", ["quick-witted"] = "speed", lucky = "critical", ["aim to kill"] = "critical",
  ["improved physique"] = "stat", brilliance = "stat", agile = "stat", robust = "stat", ["receptive body"] = "stat", ["receptive mind"] = "stat" }
for _, n in ipairs({ "light stepper", "hated", "in crowd", "expert diagnoser", "lethal ink", "sawbones", "limbcrusher", "health inspector",
  "mind warden", "cheap shot", "sticky stirrups" }) do GROUP[n] = "free:" .. n end

-- What a class needs: { level 20, level 50, level 80 }, for the maintainer's character only: another player's sets come from their own
-- traits (T.want) or from `traits set`. Each row is the maintainer's own choice: the aliases (magepve, stickpve, pariahpve,
-- bmpve, stickpvp, armourpvp, psionpvp) and the Runewarden set of 2026-12-22. A class or an activity with no row: T.want derives it.
T.SETS = {
  magi        = { hunt = { "quick-witted", "lucky", "brilliance" }, pvp = { "quick-witted", "health inspector", "brilliance" } },
  monk        = { hunt = { "nimble", "lucky", "improved physique" }, pvp = { "nimble", "health inspector", "improved physique" } },
  pariah      = { hunt = { "nimble", "lucky", "brilliance" } },
  blademaster = { hunt = { "nimble", "lucky", "health inspector" } },
  psion       = { pvp = { "nimble", "mind warden", "health inspector" } },
  runewarden  = { hunt = { "nimble", "lucky", "robust" } },
}

local function now() return getEpoch() end
local function say(text) if leviEcho then leviEcho("traits", text) elseif ataxiaEcho then ataxiaEcho(text) end end
local function cfg()
  ataxia.settings.traitPlans = ataxia.settings.traitPlans or {}
  return ataxia.settings.traitPlans
end
local function class()
  local s = gmcp and gmcp.Char and gmcp.Char.Status
  return s and type(s.class) == "string" and s.class or ""
end
local function known(cls) return ataxia_isMaintainer and ataxia_isMaintainer() and T.SETS[cls] or {} end
-- The three major traits among `slots`, or nil. Only names that we know: an empty slot can have a row of its own in the list.
local function majors(slots)
  if type(slots) ~= "table" then return nil end
  local m = { slots[20], slots[50], slots[80] }
  for i = 1, 3 do if not GROUP[m[i] or ""] then return nil end end
  return m
end
local function filled(slots)
  local n = 0
  for _, level in ipairs(T.LEVELS) do
    if slots[level] and (not T.BEFORE[level] or GROUP[slots[level]]) then n = n + 1 end
  end
  return n
end
local function read() local t = ataxia.settings.traits return type(t) == "table" and type(t.list) == "table" and t or nil end
local function has(set, name) for _, n in ipairs(set) do if n == name then return true end end return false end
local function swap(set, out, into)
  local r = {}
  for i, n in ipairs(set) do r[i] = has(out, n) and into or n end
  return r
end

--- The three major traits that we have, by slot; nil when the list was read before the slots were kept, or one is empty.
function T.current()
  local t = read()
  return majors(t and t.slots)
end

--- The traits of this class from before a reset whose refill is not proven: { slots, act, at, refusedAt }, or nil. One record for each
-- class: a change in another class must not overwrite it. It has no end in time while slots are empty.
function T.pending()
  local all = cfg().pending
  local p = type(all) == "table" and all[class()]
  return type(p) == "table" and type(p.slots) == "table" and p or nil
end
local function forget() if type(cfg().pending) == "table" then cfg().pending[class()] = nil end end
-- Slots that the reset emptied and that are still empty.
local function short()
  local p, t = T.pending(), read()
  return p ~= nil and t ~= nil and (t.class == nil or t.class == class()) and filled(t.slots or {}) < filled(p.slots)
end
T.short = short
-- A reading shows full slots: the refill is whole, by us or by the player. Else the record would put old traits into slots that are emptied
-- weeks later by hand. Not yet after a refusal: the reset can still come.
local function settle()
  local p, t = T.pending(), read()
  if p and t and (t.class == nil or t.class == class()) and not short() and now() - (p.refusedAt or 0) > T.REFUSED_FOR then forget() end
end

--- The set that this class wants for `act` ("hunt" or "pvp"), and where it comes from. nil and the reason when nothing tells.
-- With no row the other activity's set (else what we have now) changes in one place only: Lucky for a hunt, Health Inspector for a fight
-- with a player, as in each of his own pairs. Players take no critical hits from us; an ASSESS without Health Inspector costs equilibrium.
function T.want(cls, act)
  local key = tostring(cls):lower()
  local own = (cfg().sets or {})[key] or {}
  local rows, pend = known(key), T.pending()
  if own[act] then return own[act], "your own set" end
  if rows[act] then return rows[act], "the set of your " .. key .. " aliases" end
  local other = act == "hunt" and "pvp" or "hunt"
  local base = own[other] or rows[other] or T.current() or (pend and majors(pend.slots))
  if not base then return nil, "your traits are not read yet: traits" end
  if act == "pvp" then
    if has(base, "health inspector") then return base, "it has Health Inspector already" end
    if has(base, "lucky") or has(base, "aim to kill") then
      return swap(base, { "lucky", "aim to kill" }, "health inspector"), "Health Inspector for the critical-hit trait"
    end
    return base, "no critical-hit trait to give up"
  end
  if has(base, "lucky") or has(base, "aim to kill") then return base, "it has a critical-hit trait already" end
  if has(base, "health inspector") then return swap(base, { "health inspector" }, "lucky"), "Lucky for Health Inspector" end
  return base, "no Health Inspector to give up"
end

--- What of `set` we do not have.
function T.missing(set)
  local t, out = read(), {}
  for _, n in ipairs(set) do if not (t and t.list[n]) then out[#out + 1] = n end end
  return out
end

local function resetSecs() return tonumber(cfg().resetSecs) or T.RESET_SECS end
--- Seconds until the grimoire is ready again, as far as we know. 0 = ready.
function T.grimoireLeft()
  local at = tonumber(cfg().resetAt)
  return at and math.max(0, at + resetSecs() - now()) or 0
end

-- The last blow, by us or at us.
local function lastBlow()
  local b, at = bashStats or {}, 0
  for _, x in ipairs({ tonumber(b.lastDamageAt) or 0, tonumber(b.lastIncomingAt) or 0, tonumber(ataxiaTemp.playerHitAt) or 0 }) do
    if x <= now() and x > at then at = x end
  end
  return at
end

--- Why the traits cannot be changed at this moment, or nil.
function T.blocked(quiet)
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals or {}
  if ataxiaTemp.traitChange then return "a change is running" end
  if class() == "" then return "the class is not known" end
  if class():find("Dragon") or class():find("Elemental") then return "this form has its own traits" end
  if ataxiaBasher and ataxiaBasher.inMnemosyne then return "we are in the tower" end
  if ataxiaBasher and ataxiaBasher.enabled then return "the basher is on" end
  if tonumber(v.hp) == 0 then return "we are dead" end
  if v.bal ~= "1" or v.eq ~= "1" then return "balance or equilibrium is not back" end
  if ataxiaFight and ataxiaFight.isRecording and ataxiaFight.isRecording() then return "a fight is being recorded" end
  local since = now() - lastBlow()
  if since < (quiet or T.QUIET_HAND) then return string.format("the last blow was %d s ago", since) end
  local left = T.grimoireLeft()
  if left > 0 and not short() then return string.format("the grimoire is ready in %d min", math.ceil(left / 60)) end
  return nil
end

function T.running() return ataxiaTemp.traitChange ~= nil end

local function finish(ok, text)
  local c = ataxiaTemp.traitChange
  ataxiaTemp.traitChange = nil
  if ataxia_saveSettings then ataxia_saveSettings(false) end
  say(text)
  if c and c.done then c.done(ok) end
  return ok, text
end
-- The next step of the change `c`, unless another change or none runs by then. A new class has its own slots: no step may touch them.
local function later(c, seconds, fn)
  tempTimer(seconds, function()
    if ataxiaTemp.traitChange ~= c then return end
    if class() ~= "" and class() ~= c.class then
      if c.reset then cfg().resetAt = c.readAt end -- the other class must not take the grimoire for ready
      return finish(false, "<goldenrod>STOPPED<grey> -- you are " .. class() .. " now. "
        .. (c.sent and "The traits of " .. c.class .. " are saved: be " .. c.class .. " again and type <cyan>traits go" or "Nothing was changed."))
    end
    fn(c)
  end)
end
local function ask(c, fn)
  c.askedAt = now()
  send("trait list known", false)
  later(c, T.ANSWER, fn)
end
local function answered(c) local t = read() return t ~= nil and (tonumber(t.at) or 0) >= c.askedAt end
local function choose(name) send("trait select " .. name .. " confirm", false) end

local function notReset(c)
  local p = T.pending()
  if p then p.refusedAt = now() end
  cfg().refusedAt = now()
  tempTimer(T.LOOK_AGAIN, function()
    if not T.running() and class() == c.class then send("trait list known", false) end -- T.onList names empty slots
  end)
  return finish(false, "<indian_red>NOT RESET<grey> -- the list still shows your old traits; the answer of the grimoire is above. "
    .. "I look again in a minute. A grimoire of 12 or 24 hours: <cyan>traits cooldown 12")
end
-- The list shows the major traits from before the grimoire.
local function sameAsBefore(c)
  local m = T.current()
  return m ~= nil and c.before ~= nil and m[1] == c.before[1] and m[2] == c.before[2] and m[3] == c.before[3]
end

local function verify(c)
  if not answered(c) then return finish(false, "<goldenrod>NOT SURE<grey> -- no answer to TRAIT LIST KNOWN. Read it: <cyan>traits<grey>, then <cyan>traits go " .. c.act) end
  if c.reset then
    if sameAsBefore(c) then return notReset(c) end
    cfg().resetAt, cfg().refusedAt = c.readAt, nil
  end
  local gone = T.missing(c.fill)
  if #gone > 0 and not c.again then
    c.again = true
    for _, n in ipairs(gone) do choose(n) end
    return later(c, 1, function() ask(c, verify) end)
  end
  if #gone > 0 then
    return finish(false, "<indian_red>MISSING<grey> after the reset: <white>" .. table.concat(gone, ", ") .. "<grey>. Try again: <cyan>traits go " .. c.act)
  end
  local first = c.reset and not cfg().proven
  if c.reset then cfg().proven = true end
  forget()
  return finish(true, "<green>DONE<grey> -- traits for " .. (c.act == "pvp" and "PvP" or "hunting") .. ": <white>" .. table.concat(c.want, ", ")
    .. (first and "<grey>. From now on it is automatic (<cyan>traits auto off<grey> stops that)." or "<grey>."))
end

-- After READ GRIMOIRE and a new reading: the same three major traits = no reset yet, so it looks once more, LATE s later. What the list of
-- empty slots looks like is not known, so a reading that never came is no proof: then the first select is, because the game refuses it
-- with "You have no free trait slots." (trigger 812) when nothing was cleared. A refused select changes nothing. A late refusal is seen
-- by `verify`: only the list proves a reset. With no reset (`c.reset` nil) the empty slots of an unfinished one are filled.
local function fill(c)
  if c.reset and answered(c) and sameAsBefore(c) then
    if c.looked then return notReset(c) end
    c.looked = true
    return later(c, T.LATE, function() ask(c, fill) end)
  end
  ataxiaTemp.traitSlotsFull = nil
  choose(c.fill[1])
  later(c, 1.5, function()
    if c.reset and ataxiaTemp.traitSlotsFull then return notReset(c) end
    for i = 2, #c.fill do choose(c.fill[i]) end
    later(c, 1.5, function() ask(c, verify) end)
  end)
end

-- The list was read just now: what is wanted, and is a reset needed?
local function decide(c)
  if not answered(c) then return finish(false, "<goldenrod>HOLD<grey> -- no answer to TRAIT LIST KNOWN, nothing changed.") end
  local want, why = T.want(class(), c.act)
  if not want then return finish(false, "<goldenrod>HOLD<grey> -- " .. why) end
  settle()
  local refill = short() and T.pending() or nil
  if not refill and #T.missing(want) == 0 then return finish(true, "<green>READY<grey> -- you have the traits for " .. (c.act == "pvp" and "PvP" or "hunting") .. ".") end
  local slots = refill and refill.slots or read().slots or {}
  c.want, c.fill = want, {}
  for _, level in ipairs(T.LEVELS) do
    local place = T.BEFORE[level]
    local name = place and want[place] or not place and slots[level]
    if name then c.fill[#c.fill + 1] = name end
  end
  if refill then
    c.fill = T.missing(c.fill)
    cfg().resetAt, cfg().refusedAt = math.max(tonumber(cfg().resetAt) or 0, tonumber(refill.at) or 0), nil -- it did reset
    if #c.fill == 0 then
      forget()
      return finish(true, "<green>READY<grey> -- every trait is there.")
    end
    say("<goldenrod>FILLING<grey> the slots that the last reset left empty: <white>" .. table.concat(c.fill, ", "))
    return fill(c)
  end
  if not T.current() then return finish(false, "<goldenrod>HOLD<grey> -- a major slot is empty: fill it first (<cyan>trait select <name> confirm<grey>), a reset is not needed for that.") end
  if T.grimoireLeft() > 0 then return finish(false, "<goldenrod>HOLD<grey> -- the grimoire is not ready yet.") end
  c.before, c.reset, c.sent, c.readAt = T.current(), true, true, now()
  local keep = {}
  for level, name in pairs(slots) do keep[level] = name end
  cfg().pending = type(cfg().pending) == "table" and cfg().pending or {}
  cfg().pending[c.class] = { slots = keep, act = c.act, at = now() }
  local saved = not ataxia_saveSettings or pcall(ataxia_saveSettings, false) -- on the disk BEFORE the reset
  if not saved then
    ataxiaTemp.traitChange = nil
    return say("<indian_red>STOPPED<grey> -- your traits could not be saved to the disk, so nothing was reset.")
  end
  say("<goldenrod>CHANGING<grey> to " .. (c.act == "pvp" and "PvP" or "hunting") .. " traits (" .. why .. "): <white>" .. table.concat(want, ", "))
  send("read grimoire", false)
  later(c, T.ANSWER, function() ask(c, fill) end)
end

--- Change to the traits of `act`. `quiet` = the seconds without a blow. Returns true when it started, else false and the reason.
function T.go(act, quiet, done)
  local why = T.blocked(quiet)
  if why then return false, why end
  local c = { act = act, done = done, class = class() }
  ataxiaTemp.traitChange = c
  ask(c, decide)
  return true, "started"
end

--- Does `act` want a trait that we do not have, and may the system change them? (gowade waits for the balance only then.)
function T.needs(act)
  local want = T.want(class(), act)
  return T.autoOn() == true and want ~= nil and (#T.missing(want) > 0 or short())
end

--- May the system change them on its own? nil and the reason when not.
function T.autoOn()
  local c = cfg()
  if c.auto == false then return nil, "automatic traits are off (traits auto on)" end
  if not c.proven then return nil, "the first change is yours to start: traits go" end
  -- Empty slots are filled without the grimoire, so its cooldown and its refusal do not count then.
  if c.refusedAt and now() - c.refusedAt < resetSecs() and not short() then return nil, "the grimoire refused the last reset" end
  return true
end

--- An automatic change at a moment that asks for it. Says only what the player can use. Returns true when a change started.
function T.auto(act, quiet, done)
  local want = T.want(class(), act)
  local t = read()
  -- Read for this class and right already: nothing to do and nothing to say.
  if want and t and (t.class == nil or t.class == class()) and #T.missing(want) == 0 and not short() then return false, "right already" end
  local on, why = T.autoOn()
  if on then on, why = T.go(act, quiet, done) end
  T.last = why
  -- Before the first change it is said once a session: not every player owns a grimoire.
  local quietly = T.waiting or (not cfg().proven and T.told) or cfg().auto == false
  T.told = true
  if not on and not quietly then
    local names = want and table.concat(T.missing(want), ", ") or "?"
    say("<goldenrod>HOLD<grey> -- for " .. (act == "pvp" and "PvP" or "hunting") .. " you would want <white>" .. names .. "<grey>; not now: " .. why .. ".")
  end
  return on == true, why
end

--- A fight with a player has ended (misc_scripts/026). Change when it is quiet, within WAIT_PVP s; the next fight then has the right set.
function T.onFightEnd()
  if T.waiting then return false, "waiting already" end
  local on, off = T.autoOn()
  if not on then return false, off end
  local want = T.want(class(), "pvp")
  if want and #T.missing(want) == 0 and not short() then return false, "right already" end
  local w = { at = now(), class = class() }
  T.waiting = w
  local function look()
    if T.waiting ~= w then return end
    if now() - w.at > T.WAIT_PVP or class() ~= w.class or T.autoOn() == nil or T.grimoireLeft() > T.WAIT_PVP and not short() then T.waiting = nil return end
    if (ataxiaBasher and (ataxiaBasher.enabled or ataxiaBasher.inMnemosyne)) or ataxiaTemp.goWade then T.waiting = nil return end -- hunting again
    local started, why = T.auto("pvp", T.QUIET_AUTO)
    if started or why == "right already" then T.waiting = nil return end
    tempTimer(T.WAIT_EVERY, look)
  end
  tempTimer(T.WAIT_EVERY, look)
  return true, "waits for a quiet moment"
end

--- The class changed (update_stuff/004): the other class has its own set, so the saved list is not ours any more.
function T.onClass()
  tempTimer(4, function() send("trait list known", false) end)
end

--- A list was read (031): slots that a reset left empty are named, once a session for each reset.
function T.onList()
  local p = T.pending()
  if not T.running() then settle() end
  if T.running() or not short() or T.toldShort == p.at then return end
  T.toldShort = p.at
  say("<indian_red>UNFINISHED<grey> -- a reset left empty trait slots. Fill them, no reset is needed: <cyan>traits go " .. tostring(p.act))
end

--- The armour profiles leave the traits to this plan when every major slot is filled: a select would only be refused. While a
-- reset is not filled again, the free slots are for the saved traits.
function T.owns()
  if short() then return true end
  local t = read()
  return t ~= nil and (t.class == nil or t.class == class()) and T.current() ~= nil
end

function T.show()
  local cur, cls = T.current(), class()
  say("TRAITS<grey> -- " .. cls .. ", major traits now: <white>" .. (cur and table.concat(cur, ", ") or "not read yet (traits)"))
  for _, act in ipairs({ "hunt", "pvp" }) do
    local want, why = T.want(cls, act)
    local gone = want and T.missing(want) or {}
    say((act == "pvp" and "PvP" or "hunting") .. "<grey>: <white>" .. (want and table.concat(want, ", ") or "?") .. "<grey> (" .. why .. ") -- "
      .. (not want and "<goldenrod>HOLD<grey>, type <cyan>traits" or #gone == 0 and "<green>HAVE" or "<goldenrod>needs " .. table.concat(gone, ", ")))
  end
  local left = T.grimoireLeft()
  local on, why = T.autoOn()
  say("grimoire: " .. (left > 0 and "<goldenrod>WAIT<grey> " .. math.ceil(left / 60) .. " min" or "<green>READY") .. "<grey>; automatic: "
    .. (on and "<green>ON<grey> (gowade: hunting; after a fight with a player: PvP)" or "<grey>OFF -- " .. why))
  if short() then say("<indian_red>UNFINISHED<grey> -- the last reset left empty slots: <cyan>traits go") end
  local block = T.blocked()
  if block then say("<grey>not now: " .. block .. ".") end
end

function T.set(act, text)
  local set = {}
  for n in (text .. ","):gmatch("%s*(.-)%s*,") do if n ~= "" then set[#set + 1] = n:lower() end end
  if #set ~= 3 then return say("<goldenrod>HOLD<grey> -- three major traits with commas, for example: <cyan>traits set pvp nimble, health inspector, robust") end
  local seen = {}
  for _, n in ipairs(set) do
    local g = GROUP[n]
    if not g then return say("<indian_red>NO<grey> -- '" .. n .. "' is not a major trait that I know.") end
    if seen[g] then return say("<indian_red>NO<grey> -- the game does not allow " .. seen[g] .. " and " .. n .. " together.") end
    seen[g] = n
  end
  local key = class():lower()
  if key == "" then return say("<goldenrod>HOLD<grey> -- the class is not known.") end
  cfg().sets = cfg().sets or {}
  cfg().sets[key] = cfg().sets[key] or {}
  cfg().sets[key][act] = set
  if ataxia_saveSettings then ataxia_saveSettings(false) end
  say("<green>SET<grey> -- " .. key .. " " .. act .. ": <white>" .. table.concat(set, ", "))
end

--- `traits <words>`. False when the words are not ours (the alias then reads the list).
function T.command(text)
  local word, rest = tostring(text):lower():match("^(%S+)%s*(.-)%s*$")
  if word == "plan" then T.show() return true end
  if word == "go" and (rest == "" or rest == "hunt" or rest == "pvp") then
    local p = short() and T.pending()
    local act = rest ~= "" and rest or p and p.act or "hunt"
    local ok, why = T.go(act)
    if not ok then say("<goldenrod>HOLD<grey> -- " .. why .. ".") end
    return true
  end
  if word == "auto" and (rest == "on" or rest == "off") then
    cfg().auto = rest == "on"
    if ataxia_saveSettings then ataxia_saveSettings(false) end
    T.show()
    return true
  end
  if word == "cooldown" and tonumber(rest) and tonumber(rest) >= 1 and tonumber(rest) <= 48 then
    cfg().resetSecs, cfg().refusedAt = tonumber(rest) * 3600, nil
    if ataxia_saveSettings then ataxia_saveSettings(false) end
    say("<green>SET<grey> -- the grimoire resets once in " .. rest .. " h.")
    return true
  end
  if word == "set" then
    local act, names = rest:match("^(%a+)%s+(.+)$")
    if act == "hunt" or act == "pvp" then T.set(act, names) return true end
  end
  say("<cyan>traits<grey> reads them, <cyan>traits show<grey>, <cyan>traits plan<grey>, <cyan>traits go hunt<grey> or <cyan>pvp<grey>, "
    .. "<cyan>traits set pvp nimble, health inspector, robust<grey>, <cyan>traits auto on<grey> or <cyan>off<grey>, <cyan>traits cooldown 2")
  return true
end
