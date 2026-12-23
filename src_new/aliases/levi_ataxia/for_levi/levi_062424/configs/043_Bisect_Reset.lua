--[[mudlet
type: alias
name: Bisect Reset
hierarchy:
- Levi_Ataxia
- Ataxia
- Basher
- Configs
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^bisect reset$
command: ''
packageName: ''
]]--

-- `bisect reset`: forget what the BISECT send line learned from our own swings (this session) and the saved samples of the first
-- build (class_things/008, review 735). The line goes back to 20 + 14 (x sensitivity). `bisect <target>` is the game's own command
-- and is not touched: the pattern takes the word `reset` only.
if ataxia_bisectReset then ataxia_bisectReset() end
if ataxiaEcho then ataxiaEcho("BISECT line: what we learned of each target is forgotten. It is 34% again (higher with sensitivity).") end
