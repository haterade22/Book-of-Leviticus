--[[mudlet
type: alias
name: Curing Sync
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: '^levi curing sync(?: (dry|force|apply|keep|status|auto on|auto off)(?: ([a-z]+)(?: ([a-z]+\d*))?)?)?$'
command: ''
packageName: ''
]]--

-- `levi curing sync`: bring every curing set of the package's table up to date (ataxia/010_Curing_Sync.lua).
-- dry: read, list and record, write nothing. force: every set, whatever its stored hash. apply: a preview only;
-- apply <set> writes that set's differing rows (not the kept ones), apply <set> <affliction> one row. keep [<set> [<aff>]]:
-- the player's values of the rows that differ are his for good (pinned); it sends nothing.
ataxia_curingSyncCommand(matches[2], matches[3], matches[4])
