--[[mudlet
type: alias
name: Target Previous
hierarchy:
- Levi_Ataxia
- General
- Targeting
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^tprev$
command: ''
packageName: ''
]]--

-- `tprev` since 2026-12-21: `tb` was also the brazier (024_BRAZIER), and both ran on one press.
if tprio and #tprio.list > 0 then tprio.previous() end
