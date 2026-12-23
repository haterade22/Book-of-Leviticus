--[[mudlet
type: alias
name: relay off
hierarchy:
- Levi_Ataxia
- General
- Movement
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^relay$
command: ''
packageName: ''
]]--

ataxia_setPartyRelay(not ataxia_relayChoice())
ataxiaEcho("Party relay: " .. (ataxia_relayChoice() and "<green>ON<NavajoWhite>, we call to the party." or "<red>OFF<NavajoWhite>, no automatic calls to the party.")
	.. (ataxia.retardation and " While we are slowed nothing goes out." or ""))
