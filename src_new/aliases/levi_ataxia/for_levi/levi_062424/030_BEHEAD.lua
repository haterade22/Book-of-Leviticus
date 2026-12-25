--[[mudlet
type: alias
name: BEHEAD
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^bh$
command: ''
packageName: ''
]]--

-- Another player (2026-12-24): their own blade (BEHEAD takes a sword or a battleaxe, kb/raw/abadmin/weaponry_behead_1472.txt), a server
-- alias with our own prefix, and the curing stays on: nothing here turned it on again.
if not ataxia_isMaintainer() then
  local w = ataxia.settings and ataxia.settings.weapons or {}
  local blade = w.longsword or w.bastard or w.battleaxe or w.weapon1 or "longsword"
  send("clearqueue all")
  send("setalias lvbehead unwield shield/wield " .. blade .. " left/behead " .. target)
  send("queue addclear free lvbehead")
  return
end
send("curing off")
ataxiaEcho("System has been "..(ataxia.settings.paused and "<red>paused." or "<green>unpaused."))
send("clearqueue all")
send("setalias kickass unwield shield/wield longsword left/behead "..target)
send("queue addclear free kickass")
