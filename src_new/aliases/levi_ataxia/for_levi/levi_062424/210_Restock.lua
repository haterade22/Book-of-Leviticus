--[[mudlet
type: alias
name: Restock
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: '^(levi|aconfig) restock(?: (.*))?$'
command: ''
packageName: ''
]]--

-- `levi restock [dry|go|stop] [food|cures|all]` and `aconfig restock cap|food|gold|horn ...` (mnemosyne/026_Restock.lua).
-- This alias is the ONLY caller of ataxiaRestock_command: GO is typed by the maintainer, never sent by code
-- (src_new/tests/test_restock.lua reads src_new for any other caller).
if matches[2] == "aconfig" then
  ataxiaRestock_config(matches[3])
else
  ataxiaRestock_command(matches[3])
end
