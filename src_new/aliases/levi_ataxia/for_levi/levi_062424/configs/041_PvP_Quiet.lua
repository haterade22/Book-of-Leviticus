--[[mudlet
type: alias
name: PvP Quiet
hierarchy:
- Levi_Ataxia
- Ataxia
- Basher
- Configs
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^aconfig pvp(?: (\w+))?(?: (\w+))?$
command: ''
packageName: ''
]]--

-- `aconfig pvp`                    -- show the settings and this session's counts (ataxia/003, v4.7.700).
-- `aconfig pvp echo full|changes`  -- a class's round echo ([APO] and its mode line) on every press, or only when it
--                                     changes (the default).
-- `aconfig pvp repeat skip|send`   -- a round that already waits in the game's queue is not sent again (skip, the
--                                     default), or goes again on every press, as before v4.7.700 (send).
ataxia_pvpQuietCommand(matches[2], matches[3])
