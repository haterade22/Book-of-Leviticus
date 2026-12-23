--[[mudlet
type: alias
name: PvE Defences
hierarchy:
- Levi_Ataxia
- Ataxia
- Basher
- Configs
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^aconfig pvedefs(?: (\w+))?(?: (\w+))?$
command: ''
packageName: ''
]]--

-- `aconfig pvedefs`                  -- the PvE keep-list and why each defence is on it (deffing/008, v4.7.708).
-- `aconfig pvedefs on|off`           -- leave those defences down while bashing or in the tower (on, the default),
--                                       or keep every defence as in PvP (off).
-- `aconfig pvedefs add|remove <def>` -- put a defence on the list, or take it off (the defup name: cloak, levitation).
-- `aconfig pvedefs reset`            -- the default list.
ataxia_pveDefenceCommand(matches[2], matches[3])
