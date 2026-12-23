--[[mudlet
type: trigger
name: Assess
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Misc Tracking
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
- pattern: ^You glance over (\w+) and see that \w+ health is at (\d+)\/(\d+)
  type: 1
- pattern: ^Gazing upon (\w+), you establish that \w+ has (\d+) health remaining of (\d+)
  type: 1
]]--

local t, hp, mhp = matches[2], tonumber(matches[3]), tonumber(matches[4])
-- Our target's health only: the global php set before this check put a bystander's health on our target, and the
-- Depthswalker's solo CULL and MUTILATE read it (issue #179).
if not isTargeted(t) then return end
php = math.floor((hp/mhp)*100)
local hpb = math.floor(php/5)
ataxiaTemp.lastAssess = php
-- The raw numbers, when and whom: php is floored, so 3540/7000 (50.57%) reads 50, and Crescent
-- kills only at half health or less (Shikudo.wiki:358). Read by ataxia_assessAtMostHalf (monk/004).
ataxiaTemp.lastAssessHp = hp
ataxiaTemp.lastAssessMax = mhp
ataxiaTemp.lastAssessAt = getEpoch()
ataxiaTemp.lastAssessWho = t


if type(target) == "string" then
	if isTargeted(t) then
		-- From an arena's spectator stands the line also shows the mana (classleads 178, Misc 141). Its form is not
		-- captured, so what stands after the health is kept as the game wrote it, when it names the mana.
		local rest = type(line) == "string" and line:sub(#matches[1] + 1) or ""
		deleteLine()
		cecho("\n<red> +[<NavajoWhite>"..target.."<red>] HP: <SeaGreen>[<green>"..string.rep("=", hpb)..string.rep(" ", 20-hpb).."<SeaGreen>] <red>"..php.."% -- <NavajoWhite>"..hp.."/"..mhp.." ")
		if rest:lower():find("mana", 1, true) then cecho("<NavajoWhite>" .. rest:gsub("^%s*%[%d+%%%]%.?", "") .. " ") end
		-- magi_setDestroy(php) was called here for a Magi (removed v4.7.429). It was defined only in
		-- the retired levi_test_project, so every Magi assess threw after this echo. The Magi
		-- prompt's stage word (mage/004 magi.offense.stageWord) now says when destroy is ready.
    
    -- A Monk's Crescent takes half health or less. INCINERATE kills "below 40% of maximum health", 50% from one
    -- stack of burning, 55 and 60 from two and three (ABADMIN 396). The count of the stacks is V3's: each burn raises
    -- it, and the game's "diminish somewhat" line lowers it (general/025). What gives a Druid's burn is not captured.
    local kills = ataxia_isClass("monk") and php <= 49.99
    if ataxia_isClass("Druid") then
      local fire = Algedonic and Algedonic.INCINERATE or { [0] = 40, 50 }
      local stacks = haveAff("burning") and math.max(1, math.min(3, getBurningLevelV3 and getBurningLevelV3() or 1)) or 0
      kills = hp < mhp * (fire[stacks] or 50) / 100
    end
    if kills then
      ataxia_boxEcho("TARGET IS IN INSTAKILL RANGE", "NavajoWhite:chat_bg")
    end
    
	end
end
