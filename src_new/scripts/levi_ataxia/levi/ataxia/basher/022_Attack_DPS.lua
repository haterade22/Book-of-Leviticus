--[[mudlet
type: script
name: Attack DPS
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

-- DAMAGE PER SECOND OF EACH ATTACK (v4.7.761; the maintainer 2026-12-19: "We have to do analysis if the avatar attacks are
-- worse, same or better than our class attacks." and "that should be on the UI, probably on MOB damage. for DPS only. The min
-- and max and hits dont matter to ME. Just the current DPS"). One attack = its own line (trigger 824) to its "Balance used:
-- N.Ns." (curing_bals/014; for the classes of D.EQ_CLASS its "Equilibrium used"); every "Damage dealt" between (trigger 350) is its damage, crits and procs included. Its DPS is the
-- damage of its last WINDOW uses over their balance seconds. Session state on ataxiaTemp (never saved). The window shows it
-- in the MOB DAMAGE table (windows/001). Lines: kb/raw/live/2026-12-19_lupus_shrine_lycanthropy.txt (the Avatar's) and the
-- Bard flick line of trigger bard 038; the wade record of 2026-12-19 holds all four with their balance lines. The Bard's punctuate,
-- flourish and paean lines are of the death logs of 2026-12-17 and 2026-12-19 (OURS); without a name they shared the row of the class.
ataxiaAttackDps = ataxiaAttackDps or {}
local D = ataxiaAttackDps
D.WINDOW = 20
D.EQ_CLASS = { Magi = true }   -- classes whose attack spends equilibrium
-- The start of each attack's line -> its name. Trigger 824 has one pattern for each (begin of line).
D.LINES = {
  { "You flick out with the point of ", "flick" },
  { "You rake your claws across ", "claw" },
  { "You roar mightily and sink your teeth into ", "devour" },
  { "With a bestial howl you surrender to lycanthropic fury", "frenzy" },
  { "Your blade's song punctuates every jab as your movements ", "punctuate" },
  { "^You weave .+ through the air in a dazzling display", "flourish", true }, -- a Lua pattern: the weapon's name stands in it
}
-- The Warmarch boon's paean strikes BEFORE the blade in the same block, with damage of its own, and the line of the swing follows. That line
-- replaced the round in flight, so the paean's damage was lost: 20% of one flick of 2026-12-17 (OURS). It now goes over to the swing.
D.LEAD = "Your paean slams into "

local function st()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.attackDps = ataxiaTemp.attackDps or { cur = nil, by = {} }
  return ataxiaTemp.attackDps
end

function D.reset() if ataxiaTemp then ataxiaTemp.attackDps = nil end end

-- Our class's name, for a hit that no attack line named (v4.7.762; the maintainer 2026-12-19: "I would also like to see our
-- CLASS damage there too. for dps"). A hit with no named attack in flight opens a round of the class. The cost line of the
-- class's attack closes it: "Balance used", or "Equilibrium used" for D.EQ_CLASS. A named line (flick, claw) that follows
-- replaces it.
local function className()
  local c = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  c = tostring(c or "")
  if c == "" then return "class" end
  return c:sub(1, 1):upper() .. c:sub(2):lower()
end

function D.onAttack(text)
  text = tostring(text or "")
  if text:sub(1, #D.LEAD) == D.LEAD then
    st().cur = { name = className(), dmg = 0, lead = true } -- no swing line follows when the paean kills: a round of the class
    return "lead"
  end
  for _, p in ipairs(D.LINES) do
    if p[3] and text:find(p[1]) or not p[3] and text:sub(1, #p[1]) == p[1] then
      local s = st()
      local lead = s.cur and s.cur.lead and s.cur
      s.cur = { name = p[2], dmg = lead and lead.dmg or 0, crit = lead and lead.crit or nil }
      return p[2]
    end
  end
end

-- The attack in flight when the damage row that came last is the FIRST row after its line, else nil: that row is the blade's own hit. The rows
-- after it are the venom, an aura or the cleave. For the Bard's bonus from the back (basher/002 ataxiaBasher_bardBackHit).
function D.firstRow()
  local cur = st().cur
  return cur and cur.rows == 1 and not cur.lead and cur.name or nil
end

-- crit: the hit was a critical (trigger 334 sets bashStats.lastHitWasCrit before the damage line). A round with a crit is
-- left out of the DPS, its damage and its seconds (v4.7.764; the maintainer 2026-12-19: "Our DPS should be calculated
-- without critical strikes?"): a crit is luck that every attack shares, and one crit swamps a small sample (the CLAW of
-- 2026-12-19: 4 uses, one of 49134).
function D.onDamage(amount, crit)
  local s = st()
  if not s.cur then s.cur = { name = className(), dmg = 0 } end
  s.cur.dmg = s.cur.dmg + (tonumber(amount) or 0)
  s.cur.rows = (s.cur.rows or 0) + 1
  if crit then s.cur.crit = true end
end

-- Closes the attack in flight over its cost in seconds.
function D.onBalance(sec)
  local s = st()
  local cur, b = s.cur, tonumber(sec)
  s.cur = nil
  if not cur or not b or b <= 0 or cur.crit or cur.drop then return end
  local list = s.by[cur.name] or {}
  s.by[cur.name] = list
  list[#list + 1] = { cur.dmg, b }
  while #list > D.WINDOW do table.remove(list, 1) end
end

-- The one caller: trigger curing_bals/014, with "Balance" or "Equilibrium". For D.EQ_CLASS a "Balance used" (a tumble)
-- drops the class's open round; a named attack (claw) still costs balance.
function D.onUsed(kind, sec)
  if not D.EQ_CLASS[className()] then
    if kind == "Balance" then D.onBalance(sec) end
    return
  end
  local s = st()
  local cur = s.cur
  local named = cur ~= nil and cur.name ~= className()
  if kind == "Balance" then
    if named then D.onBalance(sec) else s.cur = nil end
  elseif not named then
    if cur and cur.costFirst then cur.costFirst, cur.drop = nil, true return end
    D.onBalance(sec)
  end
end

-- HELLFUMES prints its cost line BEFORE its damage (trigger magi_offense_tracking/019). Its damage runs into the next
-- attack's, with one cost line for both: that whole round is left out.
function D.onCostFirst()
  st().cur = { name = className(), dmg = 0, costFirst = true }
end

-- { {name, dps, uses}, ... } best first.
function D.rows()
  local out = {}
  for name, list in pairs(st().by) do
    local dmg, bal = 0, 0
    for _, u in ipairs(list) do dmg, bal = dmg + u[1], bal + u[2] end
    if bal > 0 then out[#out + 1] = { name, dmg / bal, #list } end
  end
  table.sort(out, function(a, b) return a[2] > b[2] end)
  return out
end
