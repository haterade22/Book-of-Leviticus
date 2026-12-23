--[[mudlet
type: alias
name: Pariah Sand
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: '^pariah sand(?: (on|off))?$'
command: ''
packageName: ''
]]--

-- `pariah sand on|off` -- whether the Pariah round lays sand (ACCURSED ETERNITY) before its trace; `pariah sand` alone
-- says the status: on or off, sand here or not, and the ETERNITY tries in this room (pariah/001 pariah.sandCommand).
if pariah and pariah.sandCommand then
  pariah.sandCommand(matches[2] ~= "" and matches[2] or nil)
else
  cecho("\n<cyan>[Pariah] The Pariah script (pariah/001) is not loaded.")
end
