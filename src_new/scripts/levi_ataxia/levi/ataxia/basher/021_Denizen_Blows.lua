--[[mudlet
type: script
name: Denizen Blows
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Basher
- Bashing
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- WHAT A DENIZEN OF THE TOWER DOES TO US, BEFORE IT DOES IT (2026-12-15).
-- The maintainer, after a death to two lesser water elementals: "we may need to conduct analysis and create a
-- database of each mob and what they afflict and typical damage they inflict (type)". The database is
-- tools/mob_db.py; 020_Denizen_Blows_Data.lua is the part of it that the package carries.
--
-- ONE FUNCTION TO ASK:   ataxiaMobs.expect(name [, ripple])  ->  nil for a denizen that we have not measured, else
--   blow     the typical damage of ONE attack, all its types together
--   big      the biggest that we measured (of a `rough` row: the typical one, no biggest is known)
--   bigKind  the main type of the biggest blow
--   types    { ["cold"] = { blow =, big =, share = 0..1 } }: names as the game prints them, "physical cutting" too
--   every    seconds between two attacks of ONE of them at this ripple (the beat of all of them when its own is not
--            measured, or nobody's at this speed: then everyKnown is false). Denizens go from one attack in 2.0 s to one in
--            1.5 s at ripple 50 (Season 3; it was ripple 40); 2.5 s at ripples 10 to 24 and 3.0 s at 5 to 9. A FAST kind (`q`
--            in its row, v4.7.847: most bosses, some strong ones) does not slow down there: 2.0 s, or its own faster number, at every ripple below 50
--   room     the typical damage of its blow for the whole room, or nil when no line of it says so
--   affs     { "asthma", ... }: what its attacks give often, its OWN only (see THE ONGOING EFFECTS)
--   effects  what the ongoing effects of the ripple add NOW: { { name = "Blazing", blow = 819, kind = "fire", every = 5.0 },
--            { name = "Meldscorned", affs = { "depression", ... }, rate = 0.86 }, ... }, sorted by name
--   x        its blow against the usual blow of a denizen (nil for a rough row); n = blows measured; rough = true: the
--            numbers come from the totals of ripples, part of them can be another denizen's
--   sure     true when the numbers are scaled to THIS player (below)
-- It sends nothing and decides nothing. Who reads it: S._roomDeadly (mnemosyne/009), ataxiaBasher_roomRatePct (the runes and the Serpent's short
-- swings) and the Bard's dance (basher/002), P.threat (basher/023). NOT S._roomRound, S._standsIn or S._tumbleInWhy: they price the blows
-- that we took this ripple (mnemosyne/018 K.knownBlow). One exception: S._standsIn asks `big` of the ripple's boss, for his rare blow (2026-12-24).
--
-- THE ONGOING EFFECTS. The maintainer, 2026-12-15: "You need to also account for the wade ongoing effects because they
-- denizens may just be afflicting us due to those". Under Meldscorned every denizen gives depression. So `affs` and `types`
-- are the denizen's own part, measured with the effects taken out, and what the effects that are on NOW add to it stands
-- beside it (ataxiaTemp.mnemAffixes, 017). Three change a blow itself: Deluge (our own measurement),
-- Feeble Spirit (physical x1.4) and Prey on the Weak (x1.25, all but unblockable), both the game's number (tools/mob_db.py, STATED).
--
-- WHOSE NUMBERS. The table is damage to the maintainer's characters, after armour, resistances and boons, at levels +200.
-- The type and `x` are true for everybody; the number is not. So B.learn compares each hit that we take with the table,
-- and the middle of the last B.KEEP answers is this player's factor, one for cutting and blunt (armour) and one for the
-- rest (resistances). Until it has B.LEAST hits, `sure` is false and the warning says `x`, not a number.

ataxiaMobs = ataxiaMobs or {}
local B = ataxiaMobs

B.KEEP  = 40     -- hits behind a factor: enough for a steady middle, few enough to follow a new boon
B.LEAST = 12
B.ONE   = 30     -- % of our maximum health: one blow of this size is worth a line
B.TEN   = 100    -- % of our maximum health in 10 s, everybody in the room and the ticks of the effects together

local PHYSICAL = { ["physical cutting"] = "cutting", ["physical blunt"] = "blunt" }
local LONG = { cutting = "physical cutting", blunt = "physical blunt" }

local function state()
  ataxiaTemp = ataxiaTemp or {}
  if type(ataxiaTemp.mobBlows) ~= "table" then ataxiaTemp.mobBlows = {} end
  local s = ataxiaTemp.mobBlows
  s.physical, s.other, s.said = s.physical or {}, s.other or {}, s.said or {}
  return s
end

local function group(kind)
  if kind == "cutting" or kind == "blunt" then return "physical" end
  if kind == "unblockable" or kind == "raw" then return nil end   -- no armour and no resistance: the number is true for everybody
  return "other"
end

-- "a lesser water elemental" -> "lesser water elemental"
function B.key(name)
  if type(name) ~= "string" then return nil end
  local k = name:lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("^an? ", "", 1):gsub("^the ", "", 1)
  return k ~= "" and k or nil
end

-- WADE STATUS "Denizen levels increased by" at a ripple: the same in each wade (kb/mechanics/denizen-blows.md; mob_db.level_of is its
-- twin, and the scheduled run compares that one with every status row).
local STEP = { [0] = -10, 0, 5, 10, 15 }
function B.level(ripple)
  ripple = math.floor(tonumber(ripple) or 0)
  if ripple < 1 then return 0 end
  return 40 * math.floor(ripple / 5) + STEP[ripple % 5]
end

local function ripple()
  local run = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.run
  return tonumber(type(run) == "table" and run.ripple or nil) or 0
end

-- The ongoing effects of this ripple, sorted: { { name, row of B.effects }, ... }
local function active()
  local out = {}
  -- The set outlives the way out. Three silent SURVEYs under a stun are no way out: there we count on (misc_scripts/005).
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) and not (ataxiaTemp and ataxiaTemp.mnemLeaveGuess) then return out end
  for name in pairs((ataxiaTemp and ataxiaTemp.mnemAffixes) or {}) do
    if B.effects and B.effects[name] then out[#out + 1] = { name, B.effects[name] } end
  end
  table.sort(out, function(a, b) return a[1] < b[1] end)
  return out
end

-- How much bigger a blow of this type is here than in the table: the level, and an effect that changes the type.
local function growth(kind, level, on)
  local g = group(kind)
  local b = g and tonumber(B.GROWTH and B.GROWTH[g]) or 0
  local f = (1 + b * level) / (1 + b * (tonumber(B.REF) or 200))
  for _, e in ipairs(on) do f = f * ((e[2].f and e[2].f[kind]) or 1) end
  return f
end

-- The beat of the denizens at a ripple: WADE STATUS "Denizen speed increased by" is ripple div 5, and the beat goes in steps.
-- The nearest measured speed that is not higher; below the first one, the first one. Second result: was it measured at this speed?
function B.beat(ripple)
  local speed, best, first = math.floor((tonumber(ripple) or 0) / 5), nil, nil
  for s in pairs(B.RHYTHM or {}) do
    if s <= speed and (not best or s > best) then best = s end
    if not first or s < first then first = s end
  end
  return B.RHYTHM and B.RHYTHM[best or first] or 2, best == speed
end

-- This player's factor for a group of types: the middle of the last hits, and how many there are. 1 until B.LEAST.
function B.factor(g)
  if not g then return 1, B.LEAST end
  local v = state()[g]
  if #v < B.LEAST then return 1, #v end
  local s = {}
  for i, x in ipairs(v) do s[i] = x end
  table.sort(s)
  return s[math.ceil(#s / 2)], #v
end

-- "Health lost: N (type)." (trigger 351). Only a hit whose line NAMES the denizen: with one denizen in the room
-- ataxiaBasher_shieldHitWho gives it every other hit too, the burning ground as well.
function B.onHit(amount, kind)
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne == true and ataxiaBasher_attackLineBefore and ataxiaBasher_shieldHitWho) then return nil end
  local text = ataxiaBasher_attackLineBefore()
  if type(text) ~= "string" then return nil end
  local who = ataxiaBasher_shieldHitWho(text)
  if not who then return nil end
  local low, key = text:lower(), tostring(B.key(who))
  if not (low:find(key, 1, true) or low:find("%f[%a]" .. key:match("(%a*)%A*$") .. "%f[%A]")) then return nil end
  return B.learn(who, amount, tostring(kind or ""):lower())
end

function B.learn(who, amount, kind)
  if ripple() < 1 then return nil end              -- after a reload, before WADE STATUS: the level is not known
  local row = B.data and B.data[B.key(who) or ""]
  kind = PHYSICAL[kind] or kind
  local g, t = group(kind), row and row.t and row.t[kind]
  amount = tonumber(amount) or 0
  if not (t and g) or row.rough or amount <= 0 then return nil end
  local v = state()[g]
  v[#v + 1] = amount / (t[1] * growth(kind, B.level(ripple()), active()))
  while #v > B.KEEP do table.remove(v, 1) end
  return v[#v]
end

function B.expect(name, atRipple)
  local row = B.data and B.data[B.key(name) or ""]
  if not row then return nil end
  local level, on = B.level(atRipple or ripple()), active()
  local beat, measured = B.beat(atRipple or ripple())
  if row.q then beat = math.min(beat, (B.beat(30))) end -- v4.7.847: a fast kind keeps its 2.0 s where the others slow down
  local out = { types = {}, every = (row.e or (B.beat(30))) * beat / (B.beat(30)), everyKnown = row.e ~= nil and measured, affs = row.a or {}, n = row.n, x = row.x,
                rough = row.rough == true, sure = true, effects = {} }
  for _, e in ipairs(on) do
    local r = e[2]
    if r.a or r.b then
      out.effects[#out.effects + 1] = { name = e[1], affs = r.a, rate = r.p, blow = r.b and r.b * B.factor(group(r.t)) or nil,
                                        kind = r.t and (LONG[r.t] or r.t) or nil, every = r.e }
    end
  end
  local sum, shares = 0, 0
  for kind, t in pairs(row.t) do
    local g = group(kind)
    local f, n = B.factor(g)
    if n < B.LEAST then out.sure = false end
    f = f * growth(kind, level, on)
    local share = t[3] / 100
    out.types[LONG[kind] or kind] = { blow = t[1] * f, big = (t[2] or t[1]) * f, share = share }
    sum, shares = sum + f * share, shares + share
  end
  local f = shares > 0 and sum / shares or 1
  local function of(kind) return kind and B.factor(group(kind)) * growth(kind, level, on) or f end
  out.blow, out.big, out.room = row.b * f, (row.m or row.b) * of(row.mk), row.r and row.r * of(row.rk) or nil
  out.bigKind = row.mk and (LONG[row.mk] or row.mk) or nil
  return out
end

-- Its main type by damage, in the game's words.
function B.mainType(e)
  local best
  for kind, t in pairs(e.types) do
    if not best or t.share > e.types[best].share or (t.share == e.types[best].share and kind < best) then best = kind end
  end
  return best
end

-- The type of its biggest blow. An attack can hold two types, so this is the biggest single one.
local function bigType(e)
  local best
  for kind, t in pairs(e.types) do
    if not best or t.big > e.types[best].big or (t.big == e.types[best].big and kind < best) then best = kind end
  end
  return best
end

local function num(n)
  local s = tostring(math.floor(n + 0.5))
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end

-- What the denizens of one room do together in 10 s, and the ticks of the effects that are on, once. here: { [key] = count }.
-- nil and why not, when the maximum health is not known or nobody here is measured. All parts are in % of it:
--   worst  the row of the one to name: the biggest single blow when one of them reaches B.ONE, else the most in 10 s
--   ten    everybody and the effects in 10 s; kinds, unknown = measured and unmeasured denizens here
function B.room(here, maxhp, atRipple)
  maxhp = tonumber(maxhp) or 0
  if maxhp <= 0 then return nil, "our maximum health is not known" end
  local out = { ten = 0, count = 0, unknown = 0, sure = true, ticks = {} }
  local most, biggest
  local keys = {}
  for key in pairs(here) do keys[#keys + 1] = key end
  table.sort(keys)
  for _, key in ipairs(keys) do
    local count, e = here[key], B.expect(key, atRipple)
    if not e then
      out.unknown = out.unknown + count
    else
      local r = { key = key, count = count, e = e, one = e.big / maxhp * 100, ten = count * e.blow * 10 / e.every / maxhp * 100 }
      out.ten, out.count, out.sure = out.ten + r.ten, out.count + count, out.sure and e.sure
      if not most or r.ten > most.ten then most = r end
      if not biggest or r.one > biggest.one then biggest = r end
      if out.count == count then                        -- the effects are the ripple's, not a denizen's: count them one time
        for _, x in ipairs(e.effects) do
          if x.blow and x.every then
            out.ten = out.ten + x.blow * 10 / x.every / maxhp * 100
            out.ticks[#out.ticks + 1] = x
          end
        end
      end
    end
  end
  if not most then return nil, "nobody here is measured" end
  out.worst = biggest.one >= B.ONE and biggest or most
  return out
end

-- Is this room dangerous to a health of `maxhp`? Returns one line, or nil and why not.
function B.danger(here, maxhp, atRipple)
  local r, why = B.room(here, maxhp, atRipple)
  if not r then return nil, why end
  local w = r.worst
  if w.one < B.ONE and r.ten < B.TEN then
    return nil, string.format("the biggest blow is %d%% of our health, and 10 s of the room are %d%%", w.one, r.ten)
  end
  local e = w.e
  local kind = e.bigKind or bigType(e) or "?"
  local blow = e.sure and string.format("up to <white>%s<reset> %s = <white>%d%%<reset> health", num(e.big), kind, math.floor(w.one + 0.5))
    or string.format("the worst is %s%s", kind, e.x and string.format(", its usual blow <white>x%.1f<reset> a denizen's", e.x) or "")
  local with = ""
  for _, x in ipairs(r.ticks) do
    with = with .. string.format(" + %s%s", x.name, r.sure and (" " .. num(x.blow) .. " " .. x.kind) or (" (" .. x.kind .. ")"))
  end
  local others = r.count - w.count
  return string.format("<indian_red>DANGER<reset> -- %s%s%s: %s%s, %severy %.1f s%s%s.", w.count > 1 and (w.count .. " x ") or "", w.key,
    others > 0 and string.format(" (+%d)", others) or "", blow, e.room and ", WHOLE ROOM" or "", e.everyKnown and "" or "about ", e.every, with,
    r.ten >= B.TEN and string.format("; <white>%s%d%%<reset> in 10 s", r.sure and "" or "about ", math.floor(r.ten + 0.5)) or "")
end

function B.on()
  return not (ataxiaBasher and ataxiaBasher.mobWarn == false)
end

-- Is this room a part of one that we spoke of in this ripple? The same denizens or fewer of them need no second line.
local function covered(here, said)
  for _, room in ipairs(said) do
    local inside = true
    for k, count in pairs(here) do if count > (room[k] or 0) then inside = false; break end end
    if inside then return true end
  end
  return false
end

-- The denizens that stand here, once the room list is in: at most ONE line for the room, and again when more or others stand here.
function B.look()
  if not B.on() then return "off" end
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne == true) then return "not in the tower" end
  local maxhp = tonumber(ataxia and ataxia.vitals and ataxia.vitals.maxhp) or 0
  local r, s, here = ripple(), state(), {}
  if s.ripple ~= r then s.ripple, s.said = r, {} end
  for _, name in pairs((ataxia and ataxia.denizensHere) or {}) do
    local k = B.key(name)
    if k and not (ataxiaBasher_isOwnDenizen and ataxiaBasher_isOwnDenizen(name)) then here[k] = (here[k] or 0) + 1 end
  end
  if covered(here, s.said) then return "said" end
  local text, why = B.danger(here, maxhp)
  if not text then return why end
  s.said[#s.said + 1] = here
  leviEcho("mnem", text)
  return "1 said"
end

-- `mnem mob [<name>|on|off]`
function B.command(arg)
  arg = (arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local low = arg:lower()
  if low == "on" or low == "off" then
    ataxiaBasher = ataxiaBasher or {}
    ataxiaBasher.mobWarn = low == "on"
    if ataxia_saveSettings then pcall(ataxia_saveSettings, false) end
    leviEcho("mnem", "DENIZEN WARNINGS -- " .. (low == "on" and "<green>ON<reset>" or "<grey>OFF<reset>") .. ".")
    return true
  end
  if low == "" then
    local n = 0
    for _ in pairs(B.data or {}) do n = n + 1 end
    local _, a = B.factor("physical")
    local _, b = B.factor("other")
    leviEcho("mnem", string.format("DENIZENS -- <white>%d<reset> measured, warnings %s. Your own hits so far: <white>%d<reset> cutting and blunt, "
      .. "<white>%d<reset> of the rest (%d of each are needed).", n, B.on() and "<green>ON<reset>" or "<grey>OFF<reset>", a, b, B.LEAST))
    leviEcho("mnem", "<cyan>mnem mob <name><reset> says what one does (a part of the name is enough).")
    return true
  end
  local want = B.key(arg)
  local names = {}
  if B.data and B.data[want] then names = { want } else
    for k in pairs(B.data or {}) do if k:find(want, 1, true) then names[#names + 1] = k end end
    table.sort(names)
  end
  if #names == 0 then
    leviEcho("mnem", "DENIZENS -- no measured denizen has \"" .. want .. "\" in its name.")
    return false
  end
  local adds = {}
  for _, x in ipairs(B.expect(names[1]).effects) do
    adds[#adds + 1] = x.name .. ": " .. (x.blow and (num(x.blow) .. " " .. x.kind .. (x.every and string.format(" every %.0f s", x.every) or "")
      .. (x.affs and ", " or "")) or "") .. (x.affs and table.concat(x.affs, ", ") or "")
  end
  for i = 1, math.min(#names, 6) do
    local k = names[i]
    local e = B.expect(k)
    local types = {}
    for kind, t in pairs(e.types) do types[#types + 1] = { kind, t } end
    table.sort(types, function(a, b) if a[2].share ~= b[2].share then return a[2].share > b[2].share end return a[1] < b[1] end)
    for j, t in ipairs(types) do
      types[j] = string.format("%s <white>%d%%<reset> (%s%s)", t[1], math.floor(t[2].share * 100 + 0.5), num(t[2].blow),
        e.rough and "" or (", up to " .. num(t[2].big)))
    end
    leviEcho("mnem", string.format("<white>%s<reset> -- %s%s; one attack every %s%.1f s%s (%d %s)%s", k, table.concat(types, ", "),
      e.room and string.format("; for the whole room <white>%s<reset>", num(e.room)) or "", e.everyKnown and "" or "about ", e.every,
      #e.affs > 0 and ("; gives " .. table.concat(e.affs, ", ")) or "", e.n, e.rough and "hits, rough" or "blows",
      e.sure and "" or ". <grey>Damage to the author's armour, not yet to yours<reset>"))
  end
  if adds[1] then leviEcho("mnem", "The effects of this ripple add, with any denizen: " .. table.concat(adds, "; ") .. ".") end
  if #names > 6 then leviEcho("mnem", "... and " .. (#names - 6) .. " more: write more of the name.") end
  return true
end

-- A room list or an arrival. 003_ataxia_RoomContents_Update fills ataxia.denizensHere from the same event, so we look after it.
ataxiaTemp = ataxiaTemp or {}
for _, id in ipairs(ataxiaTemp.mobBlowsH or {}) do pcall(killAnonymousEventHandler, id) end
ataxiaTemp.mobBlowsH = {}
local function soon(event)
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne == true) then return end
  local items = gmcp and gmcp.Char and gmcp.Char.Items
  local row = items and (event == "gmcp.Char.Items.Add" and items.Add or items.List)
  if not (row and row.location == "room") then return end
  local s = state()
  if s.due then return end
  s.due = true
  tempTimer(0, function()
    s.due = nil
    local ok, err = pcall(B.look)
    if not ok and not s.fault then s.fault = true; leviEcho("mnem", "DENIZEN WARNINGS -- a fault: " .. tostring(err)) end
  end)
end
for _, event in ipairs({ "gmcp.Char.Items.List", "gmcp.Char.Items.Add" }) do
  ataxiaTemp.mobBlowsH[#ataxiaTemp.mobBlowsH + 1] = registerAnonymousEventHandler(event, soon)
end
state().due = nil
