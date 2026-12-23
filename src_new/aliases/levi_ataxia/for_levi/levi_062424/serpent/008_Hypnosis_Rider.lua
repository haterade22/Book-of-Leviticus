--[[mudlet
type: alias
name: Serpent Hypnosis Rider
hierarchy:
- Levi_Ataxia
- Classes
- Serpent
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^srhypno(?: (on|off|wait on|wait off))?$
command: ''
packageName: ''
]]--

-- `srhypno` shows if the hypnosis chain rides on the DSTABs of zz and vv; `srhypno on|off` sets it
-- (serpent/002, getEqAction). On by default; what you type is kept over a restart (misc_scripts/057). `srhypno wait on|off`: the chain starts
-- only once a hindering affliction is stuck on him (serpent.hinderStuck), or at once (off).
if not (serpent and serpent.config and serpent.hypnosis) then
  cecho("\n<red>srhypno: the Serpent offence is not loaded.")
  return
end
local want = matches[2]
if want == "on" then
  serpent.config.hypnosisRider = true
elseif want == "off" then
  -- The chain that runs stops too. Not the one of the hypnosis modes (xx, ekhyp): they are their own choice.
  serpent.hypnosis.stopRider()
elseif want == "wait on" then
  serpent.config.hypnoWaitStuck = true
elseif want == "wait off" then
  serpent.config.hypnoWaitStuck = false
end
-- Here and not in stopRider: the game's own refusal of a step calls that too, and it stops the chain for the session only.
if want == "on" or want == "off" then ataxia_keepSetting("serpent.config.hypnosisRider") end
if want == "wait on" or want == "wait off" then ataxia_keepSetting("serpent.config.hypnoWaitStuck") end
cecho("\n<white>Serpent hypnosis chain (hypochondria) in zz and vv: "
  .. (serpent.config.hypnosisRider == false and "<red>OFF" or "<green>ON")
  .. "<white>. HYPNOTISE, SUGGEST, SEAL and SNAP each go with a dstab or a flay. An impulse that is ready goes first.")
cecho("\n<white>  It waits for a stuck hindrance: "
  .. (serpent.config.hypnoWaitStuck == false and "<red>NO" or "<green>YES")
  .. "<white> (one that is not paralysis, held through his eats; `srhypno wait on|off`).")
