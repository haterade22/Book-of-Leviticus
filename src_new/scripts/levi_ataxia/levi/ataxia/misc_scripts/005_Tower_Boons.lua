--[[mudlet
type: script
name: Tower Boons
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

-- DOES A BOON OF THE CLIMB HOLD NOW? (2026-12-16, the reviews of v4.7.703). One check for every reader of a boon flag that
-- picks a send (basher/001, 002, 005, 014, monk/004, misc_scripts/022, 004_Aff_gains_losses, trigger 336). It lives here, in
-- a script that loads before all of them, so a test that loads one of those files loads this one too.
--
-- A boon holds unless we are SURE that we are outside. Sure means: a confirmed way out (basher/001 ataxiaBasher_mnemLeft with
-- a SURVEY that names a real place, or the confirmed end of the run, a last-life death included). NOT sure:
--   * three silent SURVEY windows ("no SURVEY reply"). The same silence comes inside the tower under a stun: at ripple 41 it
--     dropped the tower mode mid-fight and we died 45 s later (kb/raw/live/survey_silence_death_2026-12-03.txt:77). A guessed
--     leave keeps the boons ON and asks SURVEY again every 15 s, each window 2 s, at most 20 times, until an answer settles it
--     (basher/001 ataxiaBasher_mnemReask). Only "You are in the <Name>." answers (trigger 352): never DIAGNOSE's "perfect health".
--   * the room id. No tower room of the five wade records (69 ids) is in the mapper's map (checked live with roomExists,
--     2026-12-16), but under Creville's Legacy the tower reported num 774 (trigger 352's note), and 774 is a mapped room
--     ("Eastern bank of the mighty Zaphar"). So a known room id does not prove outside either; it is not read here.
--   * the GMCP area. In the tower it is "" (2,302 of 2,307 room rows of the four newest wade records, 2026-12-15/16; the
--     others are the riverbank and the room after the leave), but Creville's Legacy fakes a real area inside (basher/001,
--     ataxiaBasher_areaKey: "the Northern Ithmia"), so a real area proves nothing. It is not read here.
-- `ataxiaTemp.mnemOutside` is set by the confirmed way out and cleared by every sign that we are inside (ataxiaBasher_mnemHere).
-- It is session state on ataxiaTemp, which is never saved: a reload of the package keeps it (and the boon flags, which are
-- bare globals too), and a restart of Mudlet clears both. The guessed-leave loop's timer is killed and armed again at a reload
-- (basher/001, below ataxiaBasher_mnemReask).

function ataxiaBasher_outsideConfirmed()
  return ataxiaTemp ~= nil and ataxiaTemp.mnemOutside == true
end

function ataxiaBasher_towerBoon(flag)
  return flag == true and not ataxiaBasher_outsideConfirmed()
end

-- The reason a refused boon gives in the decision log: "outside the tower" when the flag is up and the gate refused it.
function ataxiaBasher_boonWhy(flag, why)
  if flag == true then return "outside the tower" end
  return why
end
