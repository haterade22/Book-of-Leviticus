--[[mudlet
type: alias
name: Talismans
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: '^levi talismans?(?: (.+))?$'
command: ''
packageName: ''
]]--

-- `levi talismans`                    -- what each incomplete talisman still needs; the wanted ones first
-- `levi talismans <set>|<keyword>`    -- one set, or one talisman in full
-- `levi talismans wanted`             -- only the wanted list, with where each one stands
-- `levi talismans want <keyword>`     -- put a talisman on the wanted list; `unwant <keyword>` takes it off
-- `levi talismans refresh`            -- forget the saved TALISMAN INFO and ask the game again
-- Only asks the game (misc_scripts/049). It never combines, splits, trades or completes.
if ataxiaTalis_command then ataxiaTalis_command(matches[2])
else cecho("\n(LEVI): [talis] the talisman tracker is not loaded; reload the package.") end
