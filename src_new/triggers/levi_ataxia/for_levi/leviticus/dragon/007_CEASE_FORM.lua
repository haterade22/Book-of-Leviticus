--[[mudlet
type: trigger
name: CEASE FORM
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- DRAGON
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
- pattern: You cease your transformation into Dragonform.
  type: 3
- pattern: Your draconic form melts away, leaving you suddenly weaker and more vulnerable.
  type: 3
]]--

ataxia.settings.paused = false
ataxiaEcho("System has been "..(ataxia.settings.paused and "<red>paused." or "<green>unpaused."))
send("curing priority defence list reset")
-- Not when the class in GMCP is still the Dragon: the notice after the class change (deffing/002) then names the profile.
if not tostring(gmcp.Char.Status.class):find("Dragon") then ataxia_raiseClassProfile(gmcp.Char.Status.class) end
if gmcp.Char.Status.class == "Infernal" then
send("mastery on;hyena recall;order hyena follow me")
elseif gmcp.Char.Status.class == "Apostate" then
send("summon baalzadeen;summon daegger")
elseif gmcp.Char.Status.class == "Runewarden" and not line:find("cease your transformation", 1, true) then
send("falcon recall") -- Dragonform sends it "winging away to a safe haven" (2026-12-23)
end