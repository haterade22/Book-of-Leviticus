--[[mudlet
type: trigger
name: Slain Away
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
attributes:
  isActive: 'yes'
  isFolder: 'no'
  isTempTrigger: 'no'
  isMultiline: 'no'
  isPerlSlashGOption: 'no'
  isColorizerTrigger: 'no'
  isFilterTrigger: 'no'
  isSoundTrigger: 'no'
  isColorTrigger: 'no'
  isColorTriggerFg: 'no'
  isColorTriggerBg: 'no'
triggerType: 0
conditonLineDelta: 0
mStayOpen: 0
mCommand: ''
packageName: ''
mFgColor: '#ff0000'
mBgColor: '#ffff00'
mSoundFile: ''
colorTriggerFgColor: '#000000'
colorTriggerBgColor: '#000000'
patterns:
- pattern: ^You have slain (.+)\.$
  type: 1
]]--

-- A kill with no corpse in our hands: our damage over time killed a denizen in ANOTHER room, or on the ground below us while we fly (OURS, 2026-12-22
-- 09:57:57.737, "You have slain an elite Quisalis assassin." 1.5 s after we rose above him). Verbatim from
-- <profile>/wades/deaths/2026-12-14_154419.txt, 15:44:04.470, while we stood in 69942 and the razer was in 70035:
--   "You have slain a muscular angelic razer."
-- A kill in our room reads "You have slain <name>, retrieving the corpse." (2026-12-10_133835.txt 13:35:44.645), and
-- trigger 340 (Slain) owns that line; it is skipped here, so one kill is one call. A player's single-word name is
-- trigger 401's, and gives no number here. The swarm notes the victim (mnemosyne/009 S.onSlain): a nightmare formed
-- by this kill forms where it was (S._spawnPlace), and a room an escape left it in ranks as cleared again.
if line and line:find(", retrieving the corpse.", 1, true) then return end
-- "You have slain yourself." is our death (triggers 407 and 007), not a kill of our target in another room (2026-12-15).
if matches[2] == "yourself" then return end
-- "You have slain the corpse of a disfigured ghost." came 0.09 s after the ghost's own line (OURS, 2026-12-22 16:23:49.154): the swing went on into the body.
if matches[2] and matches[2]:find("^the corpse of ") then return end
local SW = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
if SW and SW.onSlain and type(target) == "number" then pcall(SW.onSlain, target, matches[2], true) end
