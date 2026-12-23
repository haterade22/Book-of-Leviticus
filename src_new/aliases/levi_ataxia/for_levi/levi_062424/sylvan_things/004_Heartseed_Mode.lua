--[[mudlet
type: alias
name: Heartseed Mode
hierarchy:
- Levi_Ataxia
- Ataxia
- Config
- Sylvan
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^hseed$
command: ''
packageName: ''
]]--

if not ataxiaTemp.heartseedMode then
	ataxiaTemp.heartseedMode = true
	ataxiaEcho("Heartseed mode enabled.")
else
	ataxiaTemp.heartseedMode = false -- a choice: AntiSylvan leaves it alone (nil would put it on again at the next Sylvan)
	ataxiaEcho("Heartseed mode disabled.") 
	
	ataxia_restorePrio("damagedleftleg")
	ataxia_restorePrio("damagedrightleg")
	ataxia_restorePrio("mangledleftleg")
	ataxia_restorePrio("mangledrightleg")
	ataxia_restorePrio("damagedleftarm")
	ataxia_restorePrio("damagedrightarm")
	ataxia_restorePrio("mangledleftarm")
	ataxia_restorePrio("mangledrightarm")
end