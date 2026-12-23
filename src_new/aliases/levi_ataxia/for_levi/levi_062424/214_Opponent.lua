--[[mudlet
type: alias
name: Opponent
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: '^levi opponent(?: (\w+))?$'
command: ''
packageName: ''
]]--

-- `levi opponent [name|list]`: what the live opponent model learned about him (ataxia/ataxia/014_Opponent_Model.lua):
-- his cure order and whether a class may act on it, his clocks, habits and the top-1 score of the order.
if ataxiaOpponent and ataxiaOpponent.command then
  ataxiaOpponent.command(matches[2])
elseif ataxiaEcho then
  ataxiaEcho("The opponent model is not loaded (ataxia/ataxia/014_Opponent_Model.lua).")
end
