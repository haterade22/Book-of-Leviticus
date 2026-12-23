--[[mudlet
type: alias
name: Fight Log
hierarchy:
- Levi_Ataxia
- Ataxia
- Basher
- Configs
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^fightlog(?: (.+))?$
command: ''
packageName: ''
]]--

-- `fightlog`                 -- status: recording or not, the folder, the last saved log
-- `fightlog on [name]`       -- record now (default name: our target); runs until `fightlog off`
-- `fightlog off`             -- stop and save
-- `fightlog auto on|off`     -- record PvP fights on our own (default on)
-- `fightlog idle <seconds>`  -- an automatic recording stops after this long with nothing naming
--                               the opponent (default 60)
-- `fightlog last`           -- show the [Keep] [Delete] [Share] line of the newest log again
-- `fightlog shared`         -- the pastes shared so far, each a link, a [delete] link and a [post] link (Discord, see below)
-- `fightlog prompt on|off`  -- the [Keep] [Delete] [Share] line at the end of a fight (default on)
-- `fightlog token <value>`  -- your ada-young token for Share (`token clear` removes it); misc_scripts/053
-- `fightlog discord`        -- status of the Discord step (webhook set or not, thread set or not, on/off); never shows the URL
-- `fightlog discord paste`  -- the webhook URL from the clipboard (a ?thread_id= in it is kept); `thread paste`: the thread's link or id;
--                              `on`, `off`, `clear`. A URL typed as an argument is refused (the command line can be recorded). misc_scripts/053
-- Logs go to <profile>/fightlogs/; in the repo, `python tools/fightlog_import.py` files them into
-- kb/raw/logs/ours/. Script: misc_scripts/026_Fight_Log.lua.
ataxiaFight.command(matches[2])
