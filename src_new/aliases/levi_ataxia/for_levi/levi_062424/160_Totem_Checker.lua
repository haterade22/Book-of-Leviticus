--[[mudlet
type: alias
name: Totem Checker
hierarchy:
- Levi_Ataxia
- Classes
- Knight
- RUNIE
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^totcheck(.*)$
command: ''
packageName: ''
]]--

local args = (matches[2] or ""):match("^%s*(.-)%s*$")

if args == "" then
  totemChecker.start()
elseif args == "stop" then
  totemChecker.stop()
elseif args == "status" then
  totemChecker.status()
elseif args:find("^runes") then
  totemChecker.setRunes(args:match("^runes%s*(.*)$"))
else
  totemChecker.echo("Usage: totcheck [stop|status|runes <slot 1> ... <slot 6>]")
end
