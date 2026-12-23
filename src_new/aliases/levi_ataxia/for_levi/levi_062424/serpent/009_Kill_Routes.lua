--[[mudlet
type: alias
name: Serpent Kill Routes
hierarchy:
- Levi_Ataxia
- Classes
- Serpent
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^srroutes(?: (on|off|adapt on|adapt off|curare first|curare model|pair on|pair strict|pair off|darkshade \d+|darkshade auto))?$
command: ''
packageName: ''
]]--

-- `srroutes` shows whether zz and vv take the route the room allows (serpent/002 serpent.pickRoute, serpent/004):
-- darkshade first where it kills soon (a lightwall in the room), else the lock. `srroutes on|off` sets it.
-- What you type is kept over a restart (misc_scripts/057). The defaults:
-- `srroutes on`.
-- `srroutes adapt on|off`: the adaptive class venom (serpent.adaptRound; on).
-- `srroutes curare first|model`: curare always first, or the opponent model's order while confident (curare always first, since v4.7.738).
-- `srroutes pair on|strict|off`: the DSTAB's second venom under the pair rule (serpent/002 pickVenom, "PAIR ACROSS HERBS";
-- on). Strict: no lock piece beside any other piece of its herb, also while paralysis is held. Off: the old
-- order, which could send two venoms one kelp eat chooses between.
-- `srroutes darkshade <s>`: the seconds darkshade takes to kill (board question ach-11). `srroutes darkshade auto`,
-- the default: the darkshade clock of the room (ataxia/023: 22 s with a lightwall, 60 s by day without).
if not (serpent and serpent.config) then
  cecho("\n<red>srroutes: the Serpent offence is not loaded.")
  return
end
local want = matches[2]
local key -- the option that this word set
if want == "on" then
  key, serpent.config.killRoutes = "killRoutes", true
elseif want == "off" then
  key, serpent.config.killRoutes = "killRoutes", false
elseif want == "adapt on" then
  key, serpent.config.adaptive = "adaptive", true
elseif want == "adapt off" then
  key, serpent.config.adaptive = "adaptive", false
elseif want == "curare first" then
  key, serpent.config.curareByModel = "curareByModel", false
elseif want == "curare model" then
  key, serpent.config.curareByModel = "curareByModel", true
elseif want == "pair on" then
  key, serpent.config.pairHerbs = "pairHerbs", true
elseif want == "pair strict" then
  key, serpent.config.pairHerbs = "pairHerbs", "strict"
elseif want == "pair off" then
  key, serpent.config.pairHerbs = "pairHerbs", false
elseif want == "darkshade auto" then
  key, serpent.config.darkshadeKill = "darkshadeKill", nil
elseif want and want:match("^darkshade %d+$") then
  local s = tonumber(want:match("(%d+)$"))
  if s and s >= 5 and s <= 120 then
    key, serpent.config.darkshadeKill = "darkshadeKill", s
  else
    cecho("\n<red>srroutes darkshade: give 5 to 120 seconds; it stays " .. tostring(serpent.config.darkshadeKill or "auto") .. ".")
  end
end
if key then ataxia_keepSetting("serpent.config." .. key) end
-- The darkshade clock of this room (serpent/004 darkClock: the setting, else ataxia/023).
local darkKill, darkWhy
if serpentRoutes and serpentRoutes.darkClock then
  darkKill, darkWhy = serpentRoutes.darkClock(serpentRoutes.liveView and serpentRoutes.liveView() or nil)
end
cecho("\n<white>Serpent kill routes in zz and vv: "
  .. (serpent.config.killRoutes == false and "<red>OFF<white> (zz is the lock, vv darkshade first, wherever you are)"
      or ("<green>ON<white> (darkshade first where it kills within " .. tostring(serpentRoutes and serpentRoutes.DARK_MODE_MAX or "?")
        .. " s: a lightwall in the room; else the lock)"))
  .. "<white>. ekstatus shows the closest route.")
cecho("\n<white>Adaptive class venom: "
  .. (serpent.config.adaptive == false and "<red>OFF<white> (the class venom always right after paralysis)"
      or "<green>ON<white> (it waits behind the kelp pieces while it stalls or his class cure is unused)")
  .. "<white>. Curare: " .. (serpent.config.curareByModel == false and "<yellow>always first"
      or "<green>his order<white> while the opponent model is confident, else first")
  .. "<white>. Darkshade kills here after <yellow>" .. (darkKill and (darkKill .. " s") or "never")
  .. "<white> (" .. tostring(darkWhy or "the routes are not loaded") .. "; ach-11).")
cecho("\n<white>Pair across herbs: " .. (serpent.config.pairHerbs == false and "<red>OFF<white> (the old venom order)"
  or serpent.config.pairHerbs == "strict" and "<yellow>STRICT<white> (no lock piece beside another piece of its herb)"
  or "<green>ON<white> (no lock piece beside another of its herb; while paralysis is held a buffer may go beside it)") .. "<white>.")
