--[[mudlet
type: trigger
name: SnB slice limb2
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Affs Post Queue - Gated
- Classes K-S
- Knight
- SnB
attributes:
  isActive: 'yes'
  isFolder: 'no'
  isTempTrigger: 'no'
  isMultiline: 'yes'
  isPerlSlashGOption: 'no'
  isColorizerTrigger: 'no'
  isFilterTrigger: 'no'
  isSoundTrigger: 'no'
  isColorTrigger: 'no'
  isColorTriggerFg: 'no'
  isColorTriggerBg: 'no'
triggerType: 0
conditonLineDelta: 1
mStayOpen: 0
mCommand: ''
packageName: ''
mFgColor: '#ff0000'
mBgColor: '#ffff00'
mSoundFile: ''
colorTriggerFgColor: '#000000'
colorTriggerBgColor: '#000000'
patterns:
- pattern: ^You slice into the (.+) of (\w+) with (.+).$
  type: 1
- pattern: '1'
  type: 5
- pattern: ^As you carve into (\w+), you perceive that you have dealt (.+)\% damage to \w+ (torso|head|left arm|right arm|right
    leg|left leg).$
  type: 1
]]--

local person = multimatches[1][3]
local maybemiss = multimatches[3][1]

if isTargeted(person) then
  targetIshere = true
  erAff("shield")

	ataxiaTemp.ignoreShield = false
   lastLimbAttack = "snbSlice"
    
end
if gmcp.Char.Status.class == "Runewarden" then
    -- the venom of the game's own rub line, else of our list (dwc_runie/008)
    local venom
    if rwsnb and rwsnb.sliceVenom then venom = rwsnb.sliceVenom() else venom = table.remove(envenomList, 1) end
    if venom then
			moveCursor(0, getLineNumber()-1)
			local affstruck = venom_to_aff(venom)
     tarAffed(affstruck)
			moveCursorEnd()
       if partyrelay and ataxia_partyCallAllowed(target) then ataxia_partyAffs(target, affstruck)
      end
    end
  end
if gmcp.Char.Status.class == "Infernal" then
    if invest ~= "agony" then
    envenomList = {}
    else
		if next(envenomList) then
			moveCursor(0, getLineNumber()-1)
			local affstruck = venom_to_aff(envenomList[1])
     tarAffed(affstruck)
			table.remove(envenomList, 1)
			moveCursorEnd()
       if partyrelay and ataxia_partyCallAllowed(target) then ataxia_partyAffs(target, affstruck)
         end
		    end
	   end
    end

-- The swordneed/shieldneed check that ended this body is gone. 3c312975 deleted both tables, so
-- it threw on every slice, and its `x == a or "b"` was always true anyway: paraslick was set
-- true each time, and nothing reads paraslick.
