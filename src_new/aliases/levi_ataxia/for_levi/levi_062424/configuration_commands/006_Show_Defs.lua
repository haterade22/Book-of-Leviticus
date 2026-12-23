--[[mudlet
type: alias
name: Show Defs
hierarchy:
- Levi_Ataxia
- Ataxia
- Defence Config
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^ashow defup$
command: ''
packageName: ''
]]--

if not ataxia.settings or not ataxia.settings.defences then return end
local d = ataxia.settings.defences
local profile = d.current
if not profile or not ((d.defup or {})[profile] or (d.keepup or {})[profile]) then return ataxiaEcho("No defence profile is on: see `defswitch`.") end
if buildDefsTable then buildDefsTable() end

-- A defence is held under its own name or under the one the server gives it (`caloric` is `insulation`). Until v4.7.806 each row
-- asked about every defence of the game, so all rows showed one and the same answer, and a kept defence that is not in the defup
-- list stopped the command.
local function held(def)
	if ataxia.defences[def] then return true end
	for name, actual in pairs(ataxiaTables.defences or {}) do
		if (name == def or actual == def) and (ataxia.defences[name] or ataxia.defences[actual]) then return true end
	end
	return false
end

local defs = {}
for def, on in pairs((d.defup or {})[profile] or {}) do
	if on == true then defs[def] = { keep = false } end
end
for def, on in pairs((d.keepup or {})[profile] or {}) do
	if on == true then defs[def] = { keep = true } end
end

ataxiaEcho("Showing "..profile.." defup (first mark: we have it, second mark: we keep it up):")
local names = {}
for def in pairs(defs) do names[#names + 1] = def end
table.sort(names)
for _, def in ipairs(names) do
	cecho("\n "..(held(def) and "<green>" or "<red>")..utf8.char(186).." "..(defs[def].keep and "<green>" or "<red>")..utf8.char(186).." <a_darkcyan>"..def)
end
send(" ")
