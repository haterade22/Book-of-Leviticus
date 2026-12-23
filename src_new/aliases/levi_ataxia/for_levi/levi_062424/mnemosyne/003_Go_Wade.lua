--[[mudlet
type: alias
name: Go Wade
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: '^go ?wade(?: (stop|go|status|force|here|mode(?: \w+(?: \d+)?)?|hoard(?: \w+)?))?$'
command: ''
packageName: ''
]]--

-- `gowade`         -- buffs, coin, portal, wade (mnemosyne/019)
-- `gowade stop`    -- end the run; curing goes on again
-- `gowade go`      -- continue after the run stopped to ask
-- `gowade status`  -- the step, the coin's hour and its 24 h cooldown
-- `gowade force`   -- the same, but a supply shortfall (mnemosyne/025) does not stop it
-- `gowade here`    -- the wade step only, when you already stand at the shattered statue
-- `gowade mode ascension [level]|off` -- the mode added to the wade command (saved; off by default: the Infinite wade)
-- `gowade hoard on|off` -- buy the dragon hoard's critical hits and experience before the wade (saved; on for the maintainer only)
ataxiaGoWade_command(matches[2] ~= "" and matches[2] or nil)
