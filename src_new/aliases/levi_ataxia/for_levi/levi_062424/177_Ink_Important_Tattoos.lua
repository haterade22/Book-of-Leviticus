--[[mudlet
type: alias
name: Ink Important Tattoos
hierarchy:
- Levi_Ataxia
- Ataxia
- Crafting
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^tat$
command: ''
packageName: ''
]]--

if not crucialTattoos then -- the TATTOOS list fills it
	ataxiaEcho("Our tattoos are not read yet: type TATTOOS first.")
elseif #crucialTattoos > 0 then
	ataxiaEcho("Going to ink a "..crucialTattoos[1].." tattoo on ourselves.")
	send("ink "..crucialTattoos[1].." on me")
else
	ataxiaEcho("We have all the necessary tattoos already!")
end