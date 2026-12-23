--[[mudlet
type: script
name: Tender Salve
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    ============================================================================
    A SALVE THAT HURTS: BURNING UNDER A PERMANENT TENDERSKIN  (2026-12-15)
    ============================================================================

    Three deaths in ripple 52 of 2026-12-15 (Runewarden; affixes Tenderised Flesh, Torrential, Famine; robed dwarves at
    11:56:25, 11:58:59 and 12:09:43). "Tenderised Flesh: You suffer permanent tenderskin and permanent sensitivity." Under it
    EVERY salve that SSC applies costs us health: "The pain of your burned skin meeting salve makes your head spin." then
    "Health lost: 920 (unblockable)." (5.59% of our 16,467 maximum; 914 of 16,369 later), and about 3% of our mana. The line
    came after mending to the body (burning), mending to the legs (a broken leg) and caloric (the insulation defence and
    shivering), so it belongs to the salve, not to burning (kb/mechanics/mnemosyne-affixes.md, "Tenderised Flesh: every
    salve hurts"). 14 salves before the three deaths: 7 for burning (the first death's killing blow was one: 692 at 692
    health), 4 for insulation after a frost hit, 2 for a broken leg, 1 for shivering.

    Burning left alone costs little: "Flames lick around you - you are on fire!" every 10 s, 28 to 133 health a tick
    (kb/afflictions/README.md, section 5). So while tenderskin is permanent:
      * BURNING stays (every level, 26 = "ignored" on the active set), and the ticks it costs are counted on the game's line;
        it is cured again when the ticks since it began have cost at least one salve's pain (rent until the rent equals the
        price, then buy), and only when that pain leaves us at or above the escape line (009 S.escapeLine) and alive;
      * NOT INSULATION (review of 2026-12-15, M5): with insulation off a frost hit gives shivering, the next one frozen, which
        caloric cures with the same pain and which slows every move. Which is cheaper during an escape is not in the data, so
        the insulation keep-up stays as it is (live check 213);
      * the set's own values go back when tenderskin stops being permanent (the ripple ends, we leave the tower), and when
        the bash set is left (008, in the same send as the switch).
    The pain's share of our health is the largest this session has measured on its own line (T.onHit), never below
    T.PAIN_SHARE.

    Not touched: limbs and restoration (a broken leg gates every escape) and frozen (it slows every move). Open: live checks
    210 to 213.

    Every burning write waits for the game's "You have set the '<name>' affliction to the <n> priority." (trigger 719); one
    the game does not confirm in CONFIRM_WAIT s goes out again, twice at most. A write in the other direction never waits for the
    last one's answer.
    Every decision, and every reason not to write, is a row in the decision log (system "curing").
]]--

ataxia = ataxia or {}
ataxia.mnemosyne = ataxia.mnemosyne or {}
local M = ataxia.mnemosyne
M.tender = M.tender or {}
local T = M.tender

-- Every level the active set can hold for burning. `burning4`/`burning5` are rows of both tables (001, 008); `burning2`/`3`
-- are rows the live sets still hold from older tables (kb/curing/server-side-curing.md, "Orphan per-stack rows"). A bare
-- `burning` never beats a level's own row, so each is written.
T.BURN_NAMES = { "burning", "burning2", "burning3", "burning4", "burning5" }
T.PARK = 26          -- "Affs with priority 26 are ignored." (the game's CURING PRIORITY LIST)
T.PAIN_SHARE = 0.0559 -- OURS, 2026-12-15: 920 of 16,467 (0.05587) and 914 of 16,369 (0.05584)
local LINK = 0.3      -- seconds from the pain or tick line to its `Health lost:` row (same packet in the record)
local CONFIRM_WAIT = 3
local MAX_TRIES = 3

local function now() return getEpoch() end

local function st()
  ataxiaTemp = ataxiaTemp or {}
  local t = ataxiaTemp.tenderSalve
  if type(t) ~= "table" then
    t = { burnCost = 0, ticks = 0 }
    ataxiaTemp.tenderSalve = t
  end
  return t
end

local function decide(action, why)
  if ataxia_decision then pcall(ataxia_decision, "curing", action, why) end
end

-- A note that repeats on every prompt is written once, until it changes.
local function noteOnce(key, action, why)
  local t = st()
  if t.lastNote == key then return end
  t.lastNote = key
  decide(action, why)
end

local function onBashSet()
  return ataxia_bashProfileActive and ataxia_bashProfileActive() == true
end

local function burning()
  if affed then return affed("burning") == true end
  local v = ataxia and ataxia.afflictions and ataxia.afflictions.burning
  if type(v) == "number" then return v > 0 end
  return v ~= nil and v ~= false
end

-- The share of our maximum health one salve costs: the largest measured, never below the default.
function T.painShare()
  return math.max(T.PAIN_SHARE, tonumber(st().painShare) or 0)
end

-- Everything the rule reads, in one table (tests build it by hand).
function T.facts()
  local v = (ataxia and ataxia.vitals) or {}
  local g = (gmcp and gmcp.Char and gmcp.Char.Vitals) or {}
  local SW = M.swarm
  return {
    perm = ataxia_permanentAff and ataxia_permanentAff("tenderskin") or nil,
    hp = (ataxiaBasher_safeHp and tonumber(ataxiaBasher_safeHp())) or tonumber(v.hp) or tonumber(g.hp),
    maxhp = tonumber(v.maxhp) or tonumber(g.maxhp),
    escape = (SW and SW.escapeLine and tonumber(SW.escapeLine())) or 35,
    hidden = (ataxia_healthHidden and ataxia_healthHidden()) and true or false,
    painShare = T.painShare(),
    burnCost = tonumber(st().burnCost) or 0,
  }
end

-- THE RULE. true = burning stays (parked), false = SSC may cure it. Pure: the reason is the second return.
function T.decide(f)
  if not f.perm then return false, "no permanent tenderskin: SSC cures burning as before" end
  local max = tonumber(f.maxhp)
  if not max or max <= 0 then return true, "permanent tenderskin (" .. tostring(f.perm) .. "), our maximum health unknown: burning stays" end
  local pain = math.ceil((tonumber(f.painShare) or T.PAIN_SHARE) * max)
  local cost = tonumber(f.burnCost) or 0
  local head = "permanent tenderskin (" .. tostring(f.perm) .. "): a salve costs " .. pain .. " health"
  if f.hidden then return true, head .. ", and our health is hidden: burning stays" end
  local hp = tonumber(f.hp)
  if not hp then return true, head .. ", our health unknown: burning stays" end
  if hp - pain <= 0 then
    return true, head .. ", and we have " .. hp .. ": the salve would kill us, burning stays"
  end
  local after = math.floor((hp - pain) * 100 / max)
  local line = tonumber(f.escape) or 35
  if after < line then
    return true, head .. ": it leaves " .. after .. "%, below the escape line " .. line .. "%, burning stays"
  end
  if cost >= pain then
    return false, head .. "; burning has cost " .. cost .. " since it began, at least one salve: cure it"
  end
  return true, head .. "; burning has cost " .. cost .. " since it began (a tick every 10 s): it stays"
end

-- What the server holds, as far as we wrote it. On the bash set the saved swap list (008) answers, so a restart of Mudlet
-- in the middle of a wade still knows.
local function haveParked()
  if onBashSet() then
    local s = ataxia.settings and ataxia.settings.bashcuring
    return (s and type(s.swaps) == "table" and s.swaps.burning == T.PARK) and true or false
  end
  return st().parked == true
end

-- The values we expect the game to confirm for a write: { [name] = value }.
local function expectFor(park)
  local out = {}
  for _, n in ipairs(T.BURN_NAMES) do
    if park then out[n] = T.PARK
    elseif onBashSet() then out[n] = ataxia_bashSetOwn and ataxia_bashSetOwn(n)
    else out[n] = ataxia_defaultPrioAff and ataxia_defaultPrioAff(n) end
  end
  return out
end

-- Write it. Returns true, or nil and why not.
local function write(park)
  if onBashSet() then
    if park then
      if not ataxia_bashSetSwap then return nil, "no bash-set swap (008)" end
      return ataxia_bashSetSwap(T.BURN_NAMES, T.PARK)
    end
    if not ataxia_bashSetRestore then return nil, "no bash-set restore (008)" end
    return ataxia_bashSetRestore(T.BURN_NAMES)
  end
  if park then
    if not ataxia_sendPrioSwap then return nil, "no priority swap (002)" end
    local parts = {}
    for _, n in ipairs(T.BURN_NAMES) do parts[#parts + 1] = "curing priority " .. n .. " " .. T.PARK end
    if not ataxia_sendPrioSwap(table.concat(parts, ";"), false) then
      return nil, "the swap is not allowed on this set now (unknown set, or a class set whose list is not read)"
    end
    st().parked = true
    return true
  end
  if not ataxia_restorePrio then return nil, "no priority restore (002)" end
  for _, n in ipairs(T.BURN_NAMES) do ataxia_restorePrio(n) end
  st().parked = false
  return true
end

-- Trigger 719, through ataxia_tenderPrioLine: the game confirmed one name.
function T.onPrioLine(aff, num)
  local e = st().expect
  if type(e) ~= "table" or type(aff) ~= "string" then return end
  aff = aff:lower():gsub("%s*%((%d+)%)", "%1") -- "burning(4)" or "burning (4)" (review L8): neither form is captured
  if e.want[aff] ~= nil and tonumber(num) == e.want[aff] then e.want[aff] = nil end
  if next(e.want) == nil then
    st().expect = nil
    decide("note", "the game confirmed every burning level at " .. (e.park and T.PARK or "the set's own value"))
  end
end
function ataxia_tenderPrioLine(aff, num) T.onPrioLine(aff, num) end

-- A write the game has not answered: wait, accept, or send again. Returns true while we still wait.
local function waiting()
  local t = st()
  local e = t.expect
  if type(e) ~= "table" then return false end
  if now() - e.at < CONFIRM_WAIT then return true end
  local missing = {}
  for n in pairs(e.want) do missing[#missing + 1] = n end
  table.sort(missing)
  t.expect = nil
  if e.want.burning == nil then
    -- The base came back. The game names a stack `burning(5)` (kb/raw/live/2026-12-15_curing-priority-stacked-name.txt) and 719 folds it to
    -- `burning5`; a level with no line is still not sent again: the write of the base proved the set took the command.
    decide("note", "no line from the game for " .. table.concat(missing, ", ") .. " in " .. CONFIRM_WAIT
      .. " s; the base was confirmed, so the write stands (live check 211)")
    return false
  end
  if (e.tries or 1) >= MAX_TRIES then
    decide("hold", "the game confirmed no burning write in " .. MAX_TRIES .. " tries: we stop sending it this ripple")
    t.gaveUp = (M.run and M.run.ripple) or true
    return false
  end
  t.retry = (e.tries or 1) + 1
  t.resend = true
  decide("note", "the game did not confirm " .. table.concat(missing, ", ") .. " in " .. CONFIRM_WAIT .. " s: sent again")
  return false
end

-- On every prompt (gmcp.Char.Vitals). Cheap when there is nothing to do.
function T.evaluate()
  local t = st()
  if not burning() then t.burnCost, t.ticks = 0, 0 end
  -- The common case, outside the tower or in a ripple without the affix: nothing of ours is up and nothing waits.
  if not (ataxia_permanentAff and ataxia_permanentAff("tenderskin")) and not haveParked() and t.expect == nil then
    t.gaveUp = nil -- a give-up lasts until the permanent tenderskin ends (review L10: with no run it lasted the session)
    return
  end
  local f = T.facts()
  local want, why = T.decide(f)
  -- A wait is for an answer to the LAST write; when the estimate has turned since, the new write goes now (re-review N1,
  -- 2026-12-15). With only the base `burning` confirmed (before v4.7.697 trigger 719 kept the stacked name unfolded, so such a line never matched; live check 211) the wait
  -- for an unpark ran its 3 s while the salve balance came back each second (11:25:03.624, 04.618, 05.686 in the raw wade
  -- record 2026-12-15_105006): up to three more stacks bought at about 920 each before the re-park.
  local e = t.expect
  if type(e) == "table" and e.park ~= want then
    t.expect, t.retry = nil, nil
  elseif waiting() then
    return
  end
  local have = haveParked()
  local resend = t.resend
  t.resend = nil
  if not resend and want == have then return end
  if t.gaveUp ~= nil and t.gaveUp == ((M.run and M.run.ripple) or true) then
    noteOnce("gaveup", "hold", "burning " .. (want and "stays" or "is cured") .. " wanted, but the game confirmed none of our writes this ripple")
    return
  end
  local ok, err = write(want)
  if not ok then
    noteOnce("fail:" .. tostring(err), "hold", (want and "burning should stay" or "burning should be cured")
      .. ", but nothing was written: " .. tostring(err) .. " (" .. why .. ")")
    return
  end
  t.lastNote = nil
  t.expect = { at = now(), park = want, want = expectFor(want), tries = t.retry or 1 }
  t.retry = nil
  decide(want and "burning stays" or "cure burning", why)
  if want and not t.said and M.echo and not (M._quiet and M._quiet()) then
    t.said = true
    M.echo("<yellow>Permanent tenderskin<reset>: every salve costs about " .. math.ceil(T.painShare() * (tonumber(f.maxhp) or 0))
      .. " health. Burning is left on (a tick every 10 s) until it costs more than one salve.")
  end
end

-- "The pain of your burned skin meeting salve makes your head spin." (trigger 151). Its `Health lost:` row follows.
function T.onPainLine() st().painLineAt = now() end
-- "Flames lick around you - you are on fire!" (trigger 148): a burning tick. Its `Health lost: N (fire).` row follows.
function T.onTickLine() st().tickLineAt = now() end

-- Trigger 351, every `Health lost:` row: one line, one number.
function T.onHit(amount, dtype)
  amount = tonumber(amount)
  if not amount or amount <= 0 then return end
  local t, n = st(), now()
  local pl, tl = tonumber(t.painLineAt), tonumber(t.tickLineAt)
  if pl and dtype == "unblockable" and n - pl >= 0 and n - pl <= LINK and t.painTaken ~= pl then
    t.painTaken = pl
    local v = (ataxia and ataxia.vitals) or {}
    local max = tonumber(v.maxhp) or tonumber(gmcp and gmcp.Char and gmcp.Char.Vitals and gmcp.Char.Vitals.maxhp)
    t.pains = (tonumber(t.pains) or 0) + 1
    t.painHp = (tonumber(t.painHp) or 0) + amount
    if max and max > 0 and amount / max > (tonumber(t.painShare) or 0) then t.painShare = amount / max end
    decide("note", "a salve under tenderskin cost " .. amount .. " health"
      .. ((max and max > 0) and string.format(" (%.2f%% of %d)", amount * 100 / max, max) or "")
      .. "; " .. t.pains .. " this session, " .. t.painHp .. " in all")
    return
  end
  if tl and dtype == "fire" and n - tl >= 0 and n - tl <= LINK and t.tickTaken ~= tl then
    t.tickTaken = tl
    t.burnCost = (tonumber(t.burnCost) or 0) + amount
    t.ticks = (tonumber(t.ticks) or 0) + 1
  end
end
function ataxia_tenderHit(amount, dtype) T.onHit(amount, dtype) end

-- ONE SALVE TAKES ONE STACK (review of 2026-12-15, M3). The raw wade record 2026-12-15_105006 at 11:25:05.791: "-aff burning (4)",
-- "+aff burning (3)", "[Curing]: APPLY MENDING TO BODY", "The fires consuming you diminish somewhat." So a salve on burning of two
-- stacks or more buys one stack, not the cure: the ticks that paid for it are spent. Without this, a denizen that adds a stack each
-- tempest kept `burnCost` above the price for good and SSC salved down to the escape line. Trigger 150: `full` is "The raging fire
-- about your skin goes out." (the count starts again at the next burning), else "The fires consuming you diminish somewhat."
function T.onBurnSalved(full)
  local t = st()
  if full then
    t.burnCost, t.ticks = 0, 0
    return
  end
  local v = (ataxia and ataxia.vitals) or {}
  local max = tonumber(v.maxhp) or tonumber(gmcp and gmcp.Char and gmcp.Char.Vitals and gmcp.Char.Vitals.maxhp)
  local price = (max and max > 0) and math.ceil(T.painShare() * max) or 0
  local was = tonumber(t.burnCost) or 0
  t.burnCost = math.max(0, was - price)
  if ataxia_permanentAff and ataxia_permanentAff("tenderskin") then
    decide("note", "a salve took one stack of burning, not all: " .. was .. " of its ticks paid for it, " .. t.burnCost .. " left")
  end
end

-- Registered at load, kill-before-register: a reload must not stack a second handler.
if ataxiaTemp and ataxiaTemp.tenderSalveHandler and killAnonymousEventHandler then
  pcall(killAnonymousEventHandler, ataxiaTemp.tenderSalveHandler)
end
if registerAnonymousEventHandler then
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.tenderSalveHandler = registerAnonymousEventHandler("gmcp.Char.Vitals", function() pcall(T.evaluate) end)
end
