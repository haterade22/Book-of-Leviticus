--[[mudlet
type: alias
name: Serpent Opener
hierarchy:
- Levi_Ataxia
- Ataxia
- Basher
- Configs
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^aconfig serpent opener(?: (runner|always|never))?$
command: ''
packageName: ''
]]--

-- `aconfig serpent opener`         -- show the setting.
-- `aconfig serpent opener runner`  -- the bow and PINSHOT open a fight only against a target that has left our room
--                                     before (ataxiaOpponent.leaves); otherwise the first round is the attack (default).
-- `aconfig serpent opener always`  -- the bow opener on every first round (not on a group press).
-- `aconfig serpent opener never`   -- no bow opener.
-- Why: the 2026-12-17 Arcturus fight: PINSHOT took 2.8 s of balance and the first DSTAB went out 6.16 s after the first
-- command (OURS), against a target who never tried to leave. serpent.config.useBowOpener overrides this setting.
local arg = matches[2]
if arg then
	ataxia.settings.serpentopener = arg
	ataxia_saveSettings(false)
end
local v = ataxia.settings.serpentopener or "runner"
ataxiaEcho("Serpent bow opener: <green>" .. v .. "<NavajoWhite> ("
	.. (v == "runner" and "the pinshot only against a target who has left our room before"
	or v == "always" and "the pinshot on every first round, not on a group press"
	or "no pinshot") .. ")")
