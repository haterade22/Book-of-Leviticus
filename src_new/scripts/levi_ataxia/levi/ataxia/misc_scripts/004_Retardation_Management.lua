--[[mudlet
type: script
name: Retardation Management
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--Borrowed and improved/made neater from Wundersys

function retardationOn()
  if not ataxia.retardation then
    ataxia.afflictions.aeon = true
    ataxia.retardation = true
    -- No party calls while slowed. Keep the player's own `relay` choice and put it back after.
    ataxiaTemp = ataxiaTemp or {}
    ataxiaTemp.relayBeforeSlow = partyrelay ~= false
    partyrelay = false
    ataxia.slowLinesOwed = true -- saved: see ataxia_slowLinesAtLogin
    setRetardationSip()
    send("curing batch off",false)
    ataxia_boxEcho("Uh oh, slowcuring toggles adjusted!", "red")
    retardationDownCheck()
  end
end

-- THE PARTY RELAY: `relay` and `levi setup combat partyrelay` come here (v4.7.806). The choice is stored in the settings: it was a plain
-- global, so each restart of Mudlet put it back on. While we are slowed the calls stay off, and the choice waits for the end of it: the
-- old writers changed the global alone, and the end of the slow put the choice from before back over it.
function ataxia_relayChoice()
  if ataxiaTemp and ataxiaTemp.relayBeforeSlow ~= nil then return ataxiaTemp.relayBeforeSlow end
  return partyrelay ~= false
end

function ataxia_setPartyRelay(on, keep)
  on = on == true
  if ataxiaTemp and ataxiaTemp.relayBeforeSlow ~= nil then
    ataxiaTemp.relayBeforeSlow = on
  else
    partyrelay = on
  end
  if keep ~= false and ataxia.settings then
    ataxia.settings.partyrelay = on
    ataxia_saveSettings(false)
  end
end

ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.relayLoadHandler then killAnonymousEventHandler(ataxiaTemp.relayLoadHandler) end
ataxiaTemp.relayLoadHandler = registerAnonymousEventHandler("ataxia system loaded", function()
  local saved = ataxia.settings and ataxia.settings.partyrelay
  if saved ~= nil then ataxia_setPartyRelay(saved, false) end
end)

function retardationOff()
  ataxia.afflictions.aeon = nil
  ataxia.retardation = false
  if ataxiaTemp and ataxiaTemp.relayBeforeSlow ~= nil then
    partyrelay = ataxiaTemp.relayBeforeSlow
    ataxiaTemp.relayBeforeSlow = nil
  end
  setNormalSip()
  send("curing batch on", false)
  ataxiaTemp.vibeSpinner = nil
  ataxia_boxEcho("Looks like we're no longer slowed", "green")
end

-- levilogin: a slow that ended on a dead link sent its normal lines to nobody, and the game stayed on sip 45, moss 0 and batch off. Mudlet
-- can report the drop seconds after it, so whether the lines arrived is not known: after any slow the next login sends them once more. A
-- running timer means that we are still slowed: it sends them. The flag is saved, for a restart of Mudlet in between.
function ataxia_slowLinesAtLogin()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.mossSent = nil -- what the game holds after a login is not known: the next wade line sends the tower's line again
  local priest = ataxia.mnemosyne and ataxia.mnemosyne.priest
  if priest and priest.atLogin then priest.atLogin() end -- the raised mana line of the ripples with corrupted priests (mnemosyne/032)
  if ataxia.retardation and retardDropDetectionTimer then return end
  if not (ataxia.slowLinesOwed or ataxia.retardation) then ataxia_mossLines() return end -- raised in a wade that a restart cut off
  ataxia.retardation, ataxia.slowLinesOwed = false, nil
  setNormalSip()
  ataxia_fontLines() -- Font of Creation that a restart cut off: mana first must not stay on outside
  send("curing batch on", false)
end

function setRetardationSip()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.mossSent = nil
  send("curing siphealth 45", false)
  send("curing sipmana 45", false)
  send("curing mosshealth 0", false)
  send("curing mossmana 0", false)
end

-- The line of the game's curing: the player's own (`levi setup sipping`), else ours. One table for the install, the end of a retardation
-- and the panel (the install had sent 80 for mana, and the first retardation made it 75).
local SIP_LINES = { siphealth = 80, sipmana = 75, mosshealth = 70, mossmana = 70, manathreshold = 45 }

-- POTASH AND MOSS AT 90% IN THE TOWER (v4.7.818). One potash gives 8% health and 8% mana, on a balance of its own (5.9 s) that no cure needs:
-- kb/mechanics/clocks.md. Under a line of 70% the server left it unused for most of a wade. A replay of our records (OURS): the wade of
-- 2026-12-21 (ripples 17 to 43) ate 26, and a line of 90% at most 325; that of 2026-12-22 (53 to 65) 159, at most 498. At 90% nothing
-- of its 8% is lost. In the tower only: it costs at least three times the potash. The player's own line (`levi setup sipping`) wins.
local TOWER_MOSS = 90
local MOSS_STOCK = 400 -- with less potash and irid moss than this in the rift the line stays: what is left is for low health
local function towerMoss()
  local b, t = ataxiaBasher, ataxiaTemp or {}
  if not (b and b.inMnemosyne or t.mnemLeaveGuess) then return nil, "not in the tower" end
  local M = ataxia.mnemosyne
  local held = M and M._heldBoons and M._heldBoons()
  if type(held) == "table" and held["Elixir Addict"] then return nil, "the boon Elixir Addict: potash and moss give nothing" end
  local rift = t.riftContents
  if type(rift) == "table" and next(rift) ~= nil then
    local n = (tonumber(rift.potash) or 0) + (tonumber(rift["irid moss"]) or tonumber(rift.irid) or 0)
    if n < MOSS_STOCK then return nil, "only " .. n .. " potash and moss in the rift" end
  end
  return TOWER_MOSS
end

-- FONT OF CREATION (v4.7.819): the denizens hit our mana and 0 mana is death, so the server sips mana first, from 90%.
local FONT_MANA = 90
local function fontHeld()
  return ataxiaBasher_towerBoon ~= nil and ataxiaBasher_towerBoon(mnemFontOfCreation) == true
end

-- On the claim, at each wade line and on the way out. ataxia.fontRaised is saved: a restart must not leave the line at 90 outside. True when it sent.
-- After a restart IN the tower the boon is not known until the BOONS list: until then the lines are the normal ones.
function ataxia_fontLines()
  if not ataxia then return false end
  local on, was = fontHeld(), ataxia.fontRaised == true
  -- The order goes through the one owner of it (Algedonic.sipMana): the player's saved choice stays his, `hh` works, and a lost order goes again.
  if Algedonic and Algedonic.sipMana and Algedonic.sipWanted(on, was) then Algedonic.sipMana("font of creation", on) end
  if on == was then return false end
  ataxia.fontRaised = on or nil
  if not ataxia.retardation then send("curing sipmana " .. ataxia_sipLine("sipmana"), false) end -- a slow sends it at its end
  if ataxia_decision then
    ataxia_decision("curing", "mana first", on and "Font of Creation is held: our mana is our life" or "Font of Creation is over: health first again")
  end
  if on and ataxiaEcho then
    ataxiaEcho("<red>Font of Creation: your MANA is your life.<reset> Escapes and sips watch it now. FOCUS and clotting still spend it.")
  end
  return true
end

function ataxia_sipLine(key)
  local sip = ataxia and ataxia.settings and ataxia.settings.sipping
  if key == "sipmana" and fontHeld() then
    return math.max(FONT_MANA, tonumber(sip and type(sip.chosen) == "table" and sip.chosen.sipmana) or 0)
  end
  local priest = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.priest
  if key == "manathreshold" and priest and priest.line then return (priest.line()) end -- no CLOT and no FOCUS under it (mnemosyne/032)
  return tonumber(sip and type(sip.chosen) == "table" and sip.chosen[key])
    or (key == "mosshealth" or key == "mossmana") and towerMoss() or SIP_LINES[key]
end

-- Sends the two moss lines when what we want differs from what we sent: on the way in, at each wade line (a boon or an empty rift can change
-- it) and when we are surely out (basher/001 ataxiaBasher_mnemOutside). ataxia.mossRaised is saved: a restart in the tower must not leave
-- the line raised outside. A slow owns the lines until its end (setNormalSip). True when it sent.
function ataxia_mossLines()
  ataxia_fontLines()
  if not ataxia or ataxia.retardation then return false, "slowed" end
  ataxiaTemp = ataxiaTemp or {}
  local tower, why = towerMoss()
  if not tower and not ataxia.mossRaised then return false, why end
  local h, m = ataxia_sipLine("mosshealth"), ataxia_sipLine("mossmana")
  local key = h .. "/" .. m
  if ataxiaTemp.mossSent == key then return false, "the game has it" end
  ataxiaTemp.mossSent, ataxia.mossRaised = key, tower and true or nil
  send("curing mosshealth " .. h, false)
  send("curing mossmana " .. m, false)
  if ataxia_decision then
    ataxia_decision("curing", "potash line", string.format("health %d%%, mana %d%%: %s", h, m, tower and "in the tower" or tostring(why)))
  end
  return true
end

ataxiaTemp = ataxiaTemp or {}
for _, id in ipairs(ataxiaTemp.mossHandlers or {}) do pcall(killAnonymousEventHandler, id) end
ataxiaTemp.mossHandlers = {}
-- "confirmed" comes at each wade line. When the flag is down (a guessed leave that was wrong) it comes BEFORE the flag is up, and "entered" follows:
-- then "entered" answers. Else we sent 70 and 90 in one moment.
ataxiaTemp.mossHandlers[1] = registerAnonymousEventHandler("mnemosyne entered", function() ataxia_mossLines() end)
ataxiaTemp.mossHandlers[2] = registerAnonymousEventHandler("mnemosyne confirmed", function()
  if ataxiaBasher and ataxiaBasher.inMnemosyne then ataxia_mossLines() end
end)

function setNormalSip()
  ataxiaTemp = ataxiaTemp or {}
  send("curing siphealth " .. ataxia_sipLine("siphealth"), false)
  send("curing sipmana " .. ataxia_sipLine("sipmana"), false)
  send("curing mosshealth " .. ataxia_sipLine("mosshealth"),false)
  send("curing mossmana " .. ataxia_sipLine("mossmana"),false)
  local sip = ataxia.settings and ataxia.settings.sipping
  if type(sip) == "table" and type(sip.chosen) == "table" and sip.chosen.manathreshold then -- chosen while we were slowed: it waited for this
    -- Ours, not a line that the player typed (basher/018): where a corrupted priest can come this is LEVI's higher line, and
    -- mnemosyne/032 P.typed would keep that number and drop the one he chose.
    ataxiaTemp.statusSendingOurs = true
    send("curing manathreshold " .. ataxia_sipLine("manathreshold"), false)
    ataxiaTemp.statusSendingOurs = nil
  end
  ataxiaTemp.mossSent = ataxia_sipLine("mosshealth") .. "/" .. ataxia_sipLine("mossmana")
  ataxia.mossRaised = towerMoss() and true or nil
end

function retardationDownCheck()
  if retardDropDetectionTimer then killTimer(retardDropDetectionTimer) end
  retardDropDetectionTimer = tempTimer(5, [[retardDropDetectionTimer = nil; if ataxia.retardation then retardationOff() end]])
end

function serversideRetardation(cure)
  if not affed("aeon") and not affed("blackout") then
    retardationOn()
  end
end