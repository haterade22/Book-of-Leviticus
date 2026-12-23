--[[mudlet
type: trigger
name: Burns Tracking
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Mage
- General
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
mFgColor: ''
mBgColor: ''
mSoundFile: ''
colorTriggerFgColor: ''
colorTriggerBgColor: ''
patterns:
- pattern: ^(\w+) bursts into flame as a fiery efreeti spins into \w+\.$
  type: 1
- pattern: ^The conflagration about (\w+) continues to rage, searing flesh from bone\.$
  type: 1
- pattern: ^The fires consuming (\w+) diminish somewhat\.$
  type: 1
- pattern: ^The raging conflagration consuming (\w+) at last sputters and dies\.$
  type: 1
]]--

local line = matches[1]

-- Efreeti burning
if line:find("fiery efreeti spins into") then
  local tgt = matches[2]
  -- xx's fire 3 hold and the efreeti reminder (mage/004 noteEfreeti, plan S). The line names no owner.
  if magi.offense.noteEfreeti then magi.offense.noteEfreeti(tgt) end
  if tgt == target then
    magi.offense.state.burns = math.min((magi.offense.state.burns or 0) + 1, 5)
    magi.offense.debugEcho("Efreeti burn -> burns:" .. magi.offense.state.burns)
    cecho(" <DimGrey>[<red>" .. magi.offense.state.burns .. "/5<DimGrey>]")
  end

-- Conflagrate ongoing
elseif line:find("conflagration about") then
  local tgt = matches[2]
  -- The tick proves the conflagration, and with it a fire, on any seat: it starts the clock of 017 again.
  if isTargeted(tgt) then
    if not haveAff("burning") then tarAffed("burning") end
    tarAffed("conflagration")
  end
  if tgt == target then
    magi.offense.state.conflagrated = true
    magi.offense.ptRelay(target .. ": Conflagrate ticking")
    magi.offense.debugEcho("Conflagrate ticking on " .. target)
  end

-- The firestorm that burns US ("The firestorm roars all about you...") is read by 004_Firestorm_tick.lua
-- (type 3, exact line). A third pattern here (type 0 with ^ and $) never matched, and its branch only echoed.

-- Burns diminishing (fires dying down on target)
-- The ONLY place a mending lowers the counter (v4.7.430): 391 used to lower it on the application
-- line just before this one, so one mending took two burns.
elseif line:find("fires consuming") then
  local tgt = matches[2]
  if isTargeted(tgt) then
    -- Pharaus's fire path 2 (mage/004, v4.7.616): a mending on a burn while a limb is broken, before the
    -- conflagration, is a target that cures burns before limbs. Read before this line clears `conflagrated`.
    -- Only a mending counts: their body salve row just before this one (noteBurnCure).
    if magi.offense.noteBurnCure then magi.offense.noteBurnCure(tgt) end
    -- That body salve row was a mending, not a restoration: 393's torso cure for it is void (noteMendingRow).
    if magi.offense.noteMendingRow then magi.offense.noteMendingRow(tgt) end
    -- Only a Magi's count is of this target's whole fire: another seat sees an efreeti at most, so its count
    -- reads 0 after one mending of four, and the burning went with it. There V3's own level counts down, and only
    -- there: a conflagration, a fire emanation and an efreeti raise the Magi's count more than V3's, so on that seat
    -- the level reached its end first, the next body salve (391) erased the burning, and pickSpell dropped DESTROY.
    -- The line never ends a conflagration: in our one log it came six times, with a tick after the fourth, and
    -- the last stack printed the line of the fourth pattern instead.
    local counted = (magi.offense.state.burns or 0) > 0 and ataxia_isClass("magi")
    local last = not counted and getBurningLevelV3 and getBurningLevelV3() <= 1
    if lowerBurningLevelV3 and not counted then lowerBurningLevelV3() end
    magi.offense.state.burns = math.max((magi.offense.state.burns or 0) - 1, 0)
    tburns = magi.offense.state.burns
    if magi.offense.state.burns == 0 then
      if counted then last = true end
      magi.offense.state.conflagrated = false
    end
    if last and haveAff("burning") and not haveAff("conflagration") then erAff("burning") end
    magi.offense.debugEcho("Burns diminishing -> burns:" .. magi.offense.state.burns)
    cecho(" <DimGrey>[<red>" .. magi.offense.state.burns .. "/5<DimGrey>]")
  end

-- The end (kb/raw/logs/ours/2026-10-12_201153_Tabethys.log:276). It printed in the place of the last "diminish",
-- after a body salve. Since 2026-10-23 only a Magi sees it; for the others the clock of 017 ends it.
elseif line:find("at last sputters and dies", 1, true) then
  local tgt = matches[2]
  if isTargeted(tgt) then
    if magi.offense.noteMendingRow then magi.offense.noteMendingRow(tgt) end
    magi.offense.state.burns, tburns = 0, 0
    magi.offense.state.conflagrated = false
    if haveAff("burning") then erAff("burning") end
    if haveAff("conflagration") then erAff("conflagration") end
  end
end
