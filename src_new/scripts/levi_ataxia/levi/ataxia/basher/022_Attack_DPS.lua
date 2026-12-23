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
-- N.Ns." (trigger 825); every "Damage dealt" between (trigger 350) is its damage, crits and procs included. Its DPS is the
-- damage of its last WINDOW uses over their balance seconds. Session state on ataxiaTemp (never saved). The window shows it
-- in the MOB DAMAGE table (windows/001). Lines: kb/raw/live/2026-12-19_lupus_shrine_lycanthropy.txt (the Avatar's) and the
-- Bard flick line of trigger bard 038; the wade record of 2026-12-19 holds all four with their balance lines.
ataxiaAttackDps = ataxiaAttackDps or {}
local D = ataxiaAttackDps
D.WINDOW = 20
-- The start of each attack's line -> its name. Trigger 824 has one pattern for each (begin of line).
D.LINES = {
  { "You flick out with the point of ", "flick" },
  { "You rake your claws across ", "claw" },
  { "You roar mightily and sink your teeth into ", "devour" },
  { "With a bestial howl you surrender to lycanthropic fury", "frenzy" },
}

local function st()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.attackDps = ataxiaTemp.attackDps or { cur = nil, by = {} }
  return ataxiaTemp.attackDps
end

function D.reset() if ataxiaTemp then ataxiaTemp.attackDps = nil end end

function D.onAttack(text)
  text = tostring(text or "")
  for _, p in ipairs(D.LINES) do
    if text:sub(1, #p[1]) == p[1] then
      st().cur = { name = p[2], dmg = 0 }
      return p[2]
    end
  end
end

-- Our class's name, for a hit that no attack line named (v4.7.762; the maintainer 2026-12-19: "I would also like to see our
-- CLASS damage there too. for dps"). Every class's attack ends in "Balance used", so a hit with no named attack in flight
-- opens a round of the class; its Balance used closes it. A named line (flick, claw) that follows replaces it.
local function className()
  local c = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  c = tostring(c or "")
  if c == "" then return "class" end
  return c:sub(1, 1):upper() .. c:sub(2):lower()
end

-- crit: the hit was a critical (trigger 334 sets bashStats.lastHitWasCrit before the damage line). A round with a crit is
-- left out of the DPS, its damage and its seconds (v4.7.764; the maintainer 2026-12-19: "Our DPS should be calculated
-- without critical strikes?"): a crit is luck that every attack shares, and one crit swamps a small sample (the CLAW of
-- 2026-12-19: 4 uses, one of 49134).
function D.onDamage(amount, crit)
  local s = st()
  if not s.cur then s.cur = { name = className(), dmg = 0 } end
  s.cur.dmg = s.cur.dmg + (tonumber(amount) or 0)
  if crit then s.cur.crit = true end
end

-- "Balance used: 1.8s." closes the attack in flight.
function D.onBalance(sec)
  local s = st()
  local cur, b = s.cur, tonumber(sec)
  s.cur = nil
  if not cur or not b or b <= 0 or cur.crit then return end
  local list = s.by[cur.name] or {}
  s.by[cur.name] = list
  list[#list + 1] = { cur.dmg, b }
  while #list > D.WINDOW do table.remove(list, 1) end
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
