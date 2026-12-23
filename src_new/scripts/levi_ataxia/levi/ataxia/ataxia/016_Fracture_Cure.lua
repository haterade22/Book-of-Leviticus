--[[mudlet
type: script
name: Fracture Cure
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    THE ELIXIR: FOR A FRACTURE, OR FOR OUR HEALTH  (v4.7.830)

    The maintainer, 2026-12-23: "if we have skull fractures and our health is good, cure skull fractures", and "skull fractures are
    prioritized highest and then cracked ribs, the other ones are just annoying but should be lower prioritized in wades".

    A fracture is cured by APPLY HEALTH, one stack for each application, on the balance of the health SIP (kb/afflictions/cure-channels.md).
    The server applies above 70% health and sips under 80%, so between the two they want the same elixir, and in a hard fight an
    application at 80% is the sip we miss two seconds later. No fixed number can be right for both, so this rule decides on every prompt:

      no fight          every fracture is cured, in the order of the bash set (008: skull 20, ribs 21, tendons and wrists 22)
      a fight           skull and ribs: at 80% health and more with 15 s to live or more; it ends under 75% or 12 s
                        tendons and wrists: at 90% and 30 s; it ends under 85% or 25 s
      else              the name goes to 26 on the bash set ("Affs with priority 26 are ignored."), and the elixir heals

    Only the bash curing set is written, through its one door for a passing value (008, ataxia_bashSetSwap), which puts the values back when the
    set is left. A fight with a player uses another set and is not touched: skull fractures at five are a kill there (PULP).
    The four lines are ASSUMED (80% is the server's own sip line). Each change is a row of the decision log, system "curing".
]]--

ataxiaFractures = ataxiaFractures or {}
local F = ataxiaFractures

F.IGNORE = 26
F.GROUPS = {
  { key = "skull and ribs", names = { "skullfractures", "crackedribs" }, hp = 80, hpOut = 75, ttl = 15, ttlOut = 12 },
  { key = "tendons and wrists", names = { "torntendons", "wristfractures" }, hp = 90, hpOut = 85, ttl = 30, ttlOut = 25 },
}
local GAP = 2       -- s between two writes for one group
local LOST, REST = 3, 30 -- after this many writes that changed nothing, one try in REST s

local function stacks(name)
  local v = ataxia and ataxia.afflictions and ataxia.afflictions[name]
  return (v == true and 1) or (type(v) == "number" and v > 0 and v) or 0
end

local function swapped(name)
  local s = ataxia.settings and ataxia.settings.bashcuring
  return (s and type(s.swaps) == "table" and s.swaps[name] == F.IGNORE) and true or false
end

-- What the rule reads. `fight` is the reason, or nil.
function F.facts()
  local M = ataxia and ataxia.mnemosyne
  local n = M and M._denizenCount and M._denizenCount() or 0
  local S = ataxiaBasher and ataxiaBasher.inMnemosyne and M and M.swarm
  return {
    fight = (n > 0 and n .. " denizen(s) here") or (S and S.state and S.state ~= "idle" and "the swarm tactic is " .. tostring(S.state)) or nil,
    hpp = ataxiaBasher_safeHpp and tonumber((ataxiaBasher_safeHpp("health"))) or tonumber(ataxia.vitals and ataxia.vitals.hpp),
    ttl = ataxiaBasher_secondsToLive and ataxiaBasher_secondsToLive() or nil,
    hidden = (ataxia_healthHidden and ataxia_healthHidden()) and true or false,
  }
end

-- Pure: may the elixir go to this group? true or false, and why. `was`: the answer before (each line has a wider end than its start).
function F.decide(g, f, was)
  if not f.fight then return true, "no fight: the elixir is free" end
  if f.hidden or not f.hpp then return false, "a fight, and our health is not known: the elixir heals" end
  local hp, ttl = was and g.hpOut or g.hp, was and g.ttlOut or g.ttl
  local head = string.format("%s, health %d%%, %s", f.fight, f.hpp, f.ttl and string.format("%.0f s to live at this rate", f.ttl) or "nothing hits us")
  if f.hpp < hp then return false, head .. string.format(" (line %d%%): the elixir heals", hp) end
  if f.ttl and f.ttl < ttl then return false, head .. string.format(" (line %d s): the elixir heals", ttl) end
  return true, head .. ": good enough to cure"
end

function F.evaluate()
  if not (ataxia_bashProfileActive and ataxia_bashProfileActive()) then return end
  local f, now
  for _, g in ipairs(F.GROUPS) do
    local have, parked = 0, false
    for _, n in ipairs(g.names) do have = have + stacks(n); parked = parked or swapped(n) end
    if have > 0 or parked then
      f, now = f or F.facts(), now or getEpoch()
      ataxiaTemp = ataxiaTemp or {}
      local T = ataxiaTemp.fractureCure or {}
      ataxiaTemp.fractureCure = T
      local t = T[g.key] or { at = 0, same = 0 }
      T[g.key] = t
      local cure, why = F.decide(g, f, not parked)
      -- Nothing to ignore when we have none of them: only the way back is written then.
      if t.cure ~= cure then t.cure, t.same = cure, 0 end
      if cure ~= parked or (not cure and have == 0) then
        t.same = 0
      elseif now - t.at >= (t.same >= LOST and REST or GAP) then
        local ok, no
        if cure then ok, no = ataxia_bashSetRestore(g.names) else ok, no = ataxia_bashSetSwap(g.names, F.IGNORE) end
        if ok then
          t.at, t.same = now, t.same + 1
          if ataxia_decision then
            pcall(ataxia_decision, "curing", (cure and "cure " or "leave ") .. g.key, string.format("%d stack(s); %s", have, why))
          end
        elseif t.no ~= no then
          t.no = no -- said once until it changes
          if ataxia_decision then pcall(ataxia_decision, "curing", "hold", "fractures (" .. g.key .. "): " .. tostring(no)) end
        end
      end
    end
  end
end

ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.fractureCureHandler and killAnonymousEventHandler then pcall(killAnonymousEventHandler, ataxiaTemp.fractureCureHandler) end
if registerAnonymousEventHandler then
  ataxiaTemp.fractureCureHandler = registerAnonymousEventHandler("gmcp.Char.Vitals", function() pcall(F.evaluate) end)
end
