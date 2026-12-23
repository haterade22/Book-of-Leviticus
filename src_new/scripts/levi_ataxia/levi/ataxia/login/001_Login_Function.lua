--[[mudlet
type: script
name: Login Function
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Login
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- Six branches of levilogin move the server to normal, and the state moves with it here. The other
-- classes send no switch, and after a restart the state says normal whatever the server is on.
-- ataxia_prioLoginRead, at the end of levilogin, asks the game for those.
function ataxia_loginCuringsetNormal()
  if classDetect and classDetect.state then classDetect.state.currentCuringset = "normal" end
  if ataxia_prioSetKnown then ataxia_prioSetKnown() end
  -- The server is on normal after this send, so bash off must not lead to a set the state no longer names.
  local bash = ataxia.settings and ataxia.settings.bashcuring
  if bash and bash.active then
    bash.restoreTo = "normal"
    -- Review H1 (2026-12-15): the profile stays active, but the server is on normal now; a swap of the bash set's door
    -- (008 ataxia_bashSetSwap) would land in normal. Shut it until the profile is switched on again.
    bash.away = "normal"
  end
  if ataxia_expectSwitch then ataxia_expectSwitch("normal") end
  send("curingset switch normal")
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.loginListWritten = true -- deffing/008 ataxia_pveLoginList: this login wrote the list
  -- Each branch sends its defup BEFORE this switch, so those priorities went into the old set and
  -- normal kept its own list (v4.7.520). defupFailsafe resets the non-keepup ones at 60 s, as before.
  if ataxia_reapplyDefencePriorities then ataxia_reapplyDefencePriorities() end
end

-- A target from the first second, so that no code joins a nil into a text. The maintainer's is a name,
-- and the `t` alias also calls it to the party. For everybody else that was a stranger's name on their
-- party channel at each login, so they get a word and no call (v4.7.568).
-- That name is no opponent (2026-12-21): the flag keeps class detect from taking his stored class as the one who fights
-- us, which held the curing sync back ("a fight: Blademaster attacks", nobody there) and switched the server to his set
-- (class_detect/001 onTargetChanged). The change event runs inside the alias.
function ataxia_loginTarget()
  if ataxia_isMaintainer() then
    ataxiaTemp = ataxiaTemp or {}
    ataxiaTemp.loginTargeting = true
    local ok, err = pcall(expandAlias, "t Penwize")
    ataxiaTemp.loginTargeting = nil
    if not ok then error(err, 0) end
    return
  end
  if target == nil or target == "" then target = "Nobody" end
end

function levilogin()
-- First, so nothing below can stop it: the link is back, and which set the server is on is not known.
if ataxia_prioLoginStart then ataxia_prioLoginStart() end
if ataxia_prioDeferredClear then ataxia_prioDeferredClear() end
if ataxia_defencePrioForget then ataxia_defencePrioForget() end -- so which defences it holds at 0 is not known either (deffing/001)
enableV3()
sendGMCP('Core.Supports.Add ["Comm.Channel 1"]')
sendGMCP('Core.Supports.Add ["IRE.Target 1"]')
sendGMCP('Core.Supports.Add ["IRE.Time 1"]')
registerAnonymousEventHandler('gmcp.Char.Vitals', 'timerOnBalUsed')
registerAnonymousEventHandler('gmcp.Char.Vitals', 'timerOnEQUsed')
ataxiaToggle("on")
ataxia.defences = {}
ataxia.afflictions = {}
ataxia.vitals = {}
-- The knight weapon-spec wield branches below run synchronously, BEFORE the first gmcp.Char.Vitals
-- event repopulates ataxia.vitals.knight via ataxia_Vitals_Update. Seed it now from the live
-- charstats (order-independent scan, replacing the old positional charstats[3]/[4] reads) so those
-- branches see the current spec. In-combat callers already have knight populated by the parser.
if gmcp.Char.Vitals and gmcp.Char.Vitals.charstats then
	for _, s in ipairs(gmcp.Char.Vitals.charstats) do
		local spec = tostring(s):match("^Spec: (.+)$")
		if spec then ataxia.vitals.knight = spec; break end
	end
end
ataxiaTemp.class = gmcp.Char.Status.class
ataxiaTemp.me = gmcp.Char.Status.name
battleRage_Timers = {}
-- The mapper is a package of its own. Without it this line stopped the whole login function (v4.7.568).
if not ataxia_mapperStub() then
  mmp.startup()
else
  ataxiaEcho("The Mudlet mapper is not installed. The area hunt (F1), <green>goto<NavajoWhite> and the escapes that walk need it: Toolbox > Package manager > mudlet-mapper.")
end
resetBashingStats()
load_Combat_Tables()
ataxia_createParry()
ataxiaCheckForMissing()
ataxia_resetOutrifted() -- the game puts all of it back into the rift at a logout and a disconnect (Changes 466)
ataxia_precacheOnce()
ataxia_precacheQueue()
populate_keepOut()
ataxia_resetPariah()

-- `anhl` and `levi setup` choose; until v4.7.802 every login turned the highlights on again. Only a save with no choice gets them on.
tempTimer(7, function()
	if ataxiaNDB.highlightNames == nil then ataxiaNDB.highlightNames = true end
	ataxiaNDB_loadHighlights()
end)

ataxia.vitals.focusbal = true
tftracking = false
dwbparrying = false
dwbexpendtorso = false
DWBWhirlDamage = DWBWhirlDamage or 0

if parrying == nil then parrying = "auto" end
ataxia.settings.use.parry = true
-- The saved mode. A plain "auto" here made a saved manual mode look automatic from the login on (v4.7.806).
ataxia.parry = selfLimbDamage and selfLimbDamage.config and selfLimbDamage.config.parryMode or "adaptive"
if ataxiaTemp.parriedLimb == nil then ataxiaTemp.parriedLimb = "none" end
if ataxia_isMaintainer() then tempTimer(10, [[send("queue add free get 50 ink from palette")]]) end
tempTimer(12, [[send("queue add free inr all")]])

tempTimer(30, [[setafflictionstackslevi()]])
tempTimer(30, [[targetresetafflictionslevi()]])
tempTimer(15, function() if ataxia_raiseAvoid then ataxia_raiseAvoid() end end)
-- Our traits decide whether ASSESS and CONTEMPLATE may be sent (misc_scripts/031, v4.7.456): read
-- once, while none are saved.
if ataxia_traitLogin then ataxia_traitLogin() end
-- Our artefact powers size the equilibrium and other numbers (misc_scripts/033, v4.7.494): read
-- once, while none are saved.
if ataxia_artefactLogin then ataxia_artefactLogin() end
-- For classes with no defup at login; the 10s throttle drops it after a defup.
tempTimer(16, [[if ataxia_metabolise then ataxia_metabolise("login") end]])
-- Every class, once: the whole defence list unless the bash set is in force (deffing/008, v4.7.706). The classes
-- that switch to normal below (ataxia_loginCuringsetNormal) have written it already.
ataxiaTemp.loginListWritten = nil
-- The bash set does not arm in the first 60 s after a login, as after a player's blow (deffing/008 ataxia_playerHitRecent).
ataxiaTemp.pveLoginAt = getEpoch()
tempTimer(17, [[if ataxia_pveLoginList then ataxia_pveLoginList() end]])
-- Alchemist robes, for the same reason; summon is once per session (class_things/004).
tempTimer(17, [[if ataxia_robesSummon then ataxia_robesSummon("login") end]])
-- Bring every curing set of the table up to date (ataxia/010, 2026-12-16): it reads each changed set from the game,
-- writes only the differences, and waits for an idle moment. The old normal-only re-send is its fallback.
tempTimer(20, [[if ataxia_curingSyncAuto then ataxia_curingSyncAuto("login") elseif ataxia_prioSyncCheck then ataxia_prioSyncCheck() end]])


slow = 0
shape = 0
tAffs = {blindness = true, deafness = true, shield = false, rebounding = false, curseward = false}
if resetStatesV3 then resetStatesV3() end
ataxia_Echo("Reset target afflictions.")
affcount = 0
can_enlighten = false
engaged = false
ataxiaTemp.parriedLimb = "none"
mindlocked = false
corrupted = false
truelock = false
softlock = false
hardlock = false
daeggerhunt = false
freshblood = false

pm = 100
php = 100
tAffs.bleed = 0
mindinvert = false
spiritinvert = false
bodyinvert = false
blast_count = 0
tburns = 0
magi = magi or {}; magi.offense = magi.offense or {}; magi.offense.state = magi.offense.state or {}
magi.offense.state.burns = 0
wantmindlock = false
need_dwcempower = true
need_falcon = true
inc_imp = false
timpale = false
rtiwaz = false
haveshadow = false
bardperformance = false
bardtempo = false
ataxia_resetTargetBals()
-- ataxiaTemp outlives a login. A dropped link can miss "You may utilise the tree tattoo again.", and
-- that would hold our tree shut. Nil is the safe side: the game refuses a touch at no real cost.
ataxiaTemp.usedTree = nil
-- The same for the class cure (FITNESS and the rest: ataxia_lockBreak sends none while this is up) and the Shaman's three invokes. Only
-- their "once again" lines clear them. False, not nil, as their triggers write it.
ataxiaTemp.activeCureUsed = nil
ataxiaTemp.coagulate, ataxiaTemp.bloodlet, ataxiaTemp.relapse = false, false, false
if ataxia_slowLinesAtLogin then ataxia_slowLinesAtLogin() end -- the sip, moss and batch lines of a slow (misc_scripts/004)
-- A round sent while the link was down recorded alias text the server never got (ataxia/003). The
-- next round sets the alias again.
ataxiaTemp.roundSend = nil
-- And the party stamps (ataxia/016 ataxia_inParty): a refusal or a party line of the last session says nothing about
-- this one, and a refusal kept would silence every party call until a channel list came.
ataxiaTemp.partyRefusedAt, ataxiaTemp.partySeenAt = nil, nil
-- The same for the bash alias (ataxia/003, `bashSend.body` is the text we last SENT): a lost setalias left
-- the game's body at the no-op, and no setalias went out until the round changed (2026-12-07 review, F2).
ataxiaTemp.bashSend = nil
ataxia_loginTarget()
tempTimer(14, [[send("queue add freestand wear armour")]])



if gmcp.Char.Status.class == "Depthswalker" then
	ataxia_depthswalkerReset()
  ataxia_depthswalkerReset()
  send("wield left scythe;wield right shield")
  send("queue add eq shadow cloak")
  
end

if gmcp.Char.Status.class == "Monk" then
if gmcp.Char.Vitals.charstats[4]:find("Stance") == 1 then
expandAlias("defswitch tek")
expandAlias("defup tek")
else
expandAlias("defswitch shi")
expandAlias("defup shi")
-- v4.7.456: the staff's item id, not the bare keyword "staff", which can wield an illusion staff
-- (shikudo.staffRef, shikudo/006). With no id known yet it is still "staff".
send("wield "..((shikudo and shikudo.staffRef) and shikudo.staffRef() or ataxia.getWeapon("staff2")))
ataxia_loginCuringsetNormal()
end
end

if gmcp.Char.Status.class == "Psion" then
expandAlias("defswitch psion")
expandAlias("defup psion")
send("wield shield")
ataxia_loginCuringsetNormal()
end

if gmcp.Char.Status.class == "Bard" then
expandAlias("defswitch bard")
expandAlias("defup bard")
send("wield left rapier;wield right lyre")
send("compose paean sonata scherzo maqam prelude")
ataxia_loginCuringsetNormal()
end


if gmcp.Char.Status.class == "Apostate" then
expandAlias("defswitch apoo")
expandAlias("defup apoo")
send("wield right shield;summon baalzadeen;summon daegger")
ataxia_loginCuringsetNormal()
end

if gmcp.Char.Status.class == "Blademaster" then
expandAlias("defswitch bm")
expandAlias("defup bm")
send("unwield left;unwield right;sheathe blade")
ataxia_loginCuringsetNormal()
end

if gmcp.Char.Status.class == "Serpent" then
expandAlias("defswitch serp")
expandAlias("defup serp")
send("wield right dirk;wield left shield")
ataxia_loginCuringsetNormal()
end

if gmcp.Char.Status.class == "Runewarden" then
  if ataxia.vitals.knight == "Dual Blunt" then 
    send("wield left "..ataxia.getWeapon("mstar1").."; wield right "..ataxia.getWeapon("mstar2"))
    expandAlias("defswitch rdwb")
    expandAlias("defup rdwb")
  end

  if ataxia.vitals.knight == "Sword and Shield" then 
    send("wield left longsword;wield right shield")
    send("queue add free empower priority set isaz sleizak inguz")
    expandAlias("defswitch rdwc")
    expandAlias("defup rdwc")
    end

  if ataxia.vitals.knight == "Dual Cutting" then 
    send("wield left "..ataxia.getWeapon("weapon1")..";wield right "..ataxia.getWeapon("weapon2"))
    send("empower priority set isaz sleizak kena")
    expandAlias("defswitch rdwc")
    expandAlias("defup rdwc")
  end


  if ataxia.vitals.knight == "Two Handed" then 
    send("wield bastard")
    send("empower priority set isaz sleizak tiwaz")
    expandAlias("defswitch rdwc")
    expandAlias("defup rdwc")
    end
send("falcon recall")
end

if ataxia_isClass("infernal") then
	if ataxia.vitals.knight == "Sword and Shield" then 
  send("wield left longsword;wield right shield")
  expandAlias("defswitch isnb")
  expandAlias("defup isnb")
  send("mastery on;hyena recall;order hyena follow me")
  end
  if ataxia.vitals.knight == "Dual Blunt" then 
    send("wield left "..ataxia.getWeapon("mstar1").."; wield right "..ataxia.getWeapon("mstar2"))
    expandAlias("defswitch idwb")
    expandAlias("defup idwb")
  end
if ataxia.vitals.knight == "Dual Cutting" then 
    send("unwield left;unwield right;wield left "..ataxia.getWeapon("weapon1").."; wield right "..ataxia.getWeapon("weapon2"))
    expandAlias("defswitch idwc")
    expandAlias("defup idwc")
end
if ataxia.vitals.knight == "Two Handed" then 
  send("wield bastard")
  expandAlias("defswitch i2h")
  expandAlias("defup i2h")
  send("hyena recall;order hyena follow me")
  end
  tempTimer(20, [[send("wear armour;hellforge channel relentless;hellforge channel conqueror")]])
  send("queue add freestand hyena recall")
end

if  gmcp.Char.Status.class == "earth Elemental Lord" then
expandAlias("defup earthlord")
tempTimer(20,[[send("terran tremorsense")]])
end
if ataxia_isClass("Silver Dragon") then
	expandAlias("defup dragon")
end
if ataxia_isClass("Blue Dragon") then
	expandAlias("defup dragon")
end
if ataxia_isClass("Golden Dragon") then
	expandAlias("defup dragon")
end
if ataxia_isClass("Red Dragon") then
	expandAlias("defup dragon")
end
if ataxia_isClass("Green Dragon") then
	expandAlias("defup dragon")
end
if ataxia_isClass("Black Dragon") then
	expandAlias("defup dragon")
end

if ataxia_isClass("Earth Lord") then
	expandAlias("defup earth")
end


sendGMCP("IRE.Rift.Request")
sendGMCP("Char.Skills.Get {}") -- request Char.Skills.Groups -> ataxiaGmcpConsumers caches ataxia.skills

if ataxia.settings.autogallop and mmp.settings and mmp.settings.setOption then
	mmp.settings:setOption("gallop", false)
end

-- The game must not split lines: long trigger patterns match only a whole line (v4.7.441).
-- `aconfig screenwidth off` leaves the game's setting alone.
if tonumber(ataxia.settings.screenwidth) then
	send("config screenwidth " .. ataxia.settings.screenwidth, false)
end

-- The game prints each cost (`Balance used: 2.8s.`), so every fight log holds the true costs.
-- Off by default; `aconfig seebalances on` sends it here. Off leaves the game's setting alone.
if ataxia.settings.seebalances then
	send("config seebalances yes", false)
end




tempTimer(7, [[ sendAll("allies", "enemies") ]])

raiseEvent("logged in")

-- Last, after the branches above have sent their switch to normal.
if ataxia_prioLoginRead then ataxia_prioLoginRead() end

end