--[[mudlet
type: script
name: Hidden Afflictions
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- System-related
- Curing Stuff
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- THE HIDDEN COUNT (`ataxia.afflictions.unknown`, 2026-12-16). It goes up by one at each "You are confused as to
-- the effects of the venom." (004 confirmedUnknownAff). Until this script nothing lowered it but two lines (the
-- hobble and the disloyal coward, unknown_checks/001 and 003) and a full gmcp Char.Afflictions.List: in the Bard
-- wade of 2026-12-16 the prompt showed 24 while the game's DIAGNOSE named 4 (E:/TAOM-handover/sessions/
-- achaea-hidden-affs-2026-12-16.md, OURS). Two facts lower it now:
--   1. THE CURE. Server-side curing cures a hidden affliction BY NAME: the game sends gmcp Char.Afflictions.Remove
--      for it, with no Add before it (798 such removes in 6 raw wade records, OURS). A Remove of a name that we did
--      not hold and did not predict lowers the count by one (ataxia_hiddenRemoved, called by 004 lostAff).
--      A `curing predict X` is sent by us and gets no Add either, but its cure sends a Remove (98 predicts and 35
--      `-aff recklessness` against 4 `+aff recklessness`, 2026-12-16_160930_Bard.log): so we note each predict
--      (sysDataSendRequest), and its Remove does not lower the count.
--      ORDER: gmcp comes before the text of its packet, and the +1 lands on the line AFTER the venom line. A Remove
--      in the venom's own packet therefore lowers the count before that venom is counted. At 0 it is lost (floor 0):
--      an unheld Remove came earlier in the same prompt window as 10 of 2,414 hidden lines (OURS, UNCHECKED, an
--      upper bound of that case).
--   2. THE ANSWER. A DIAGNOSE names every affliction. When its answer ends, the count becomes the number of
--      afflictions it named that our table does not hold and that we did not predict (ataxia_diagnoseAnswer): 0
--      when the game's full list came with it (gmcp first, so the list is in the table by then), else the ones
--      only the text told us, and their own Removes then lower it as in 1. The game line is the authority; the
--      full list stays the other reset (004 afflictionList).
-- What stays: a venom of an affliction we already hold prints the same line, so the count is an upper bound.

-- The game's DIAGNOSE text of each affliction, lower case, without the leading "You are:". GENERATED from
-- kb/afflictions/afflictions.json ("diagnose", the record's key or its `alias_of`); test_hidden_afflictions.lua
-- fails when the two differ. A text that two afflictions share names both.
local DIAG_TEXTS = {
  ["a certified hypochondriac."] = "hypochondria",
  ["a conflagration rages about you."] = "conflagration",
  ["a stuttering fool."] = "stuttering",
  ["a victim of healthleech."] = "healthleech",
  ["a victim of manaleech."] = "manaleech",
  ["ablaze."] = "burning",
  ["afflicted by a crippled left arm."] = "brokenleftarm",
  ["afflicted by a crippled left leg."] = "brokenleftleg",
  ["afflicted by a crippled right arm."] = "brokenrightarm",
  ["afflicted by a crippled right leg."] = "brokenrightleg",
  ["afflicted by fear."] = "fear",
  ["afflicted by haemophilia."] = "haemophilia",
  ["afflicted by horrible asthma."] = "asthma",
  ["afflicted by lapses in consciousness."] = "lapsingconsciousness",
  ["afflicted by thin blood."] = "scytherus",
  ["afflicted by unbearable shyness."] = "shyness",
  ["afflicted with clumsiness."] = "clumsiness",
  ["afflicted with terrible itching."] = "itching",
  ["afflicted with the curse of the aeon."] = "aeon",
  ["afraid of heights."] = "vertigo",
  ["agoraphobic."] = "agoraphobia",
  ["allergic to sunlight."] = "darkshade",
  ["an insomniac."] = "insomnia",
  ["anorexic."] = "anorexia",
  ["behaving like a love-struck fool."] = "lovestruck",
  ["being consigned to the flame."] = "pyre",
  ["being constricted by vines."] = "constricted",
  ["being fed on by the maggots of palpatar."] = "palpatarfeed",
  ["being plagued by a blustering gale."] = "airfisted",
  ["being sapped by the power of the loshre rune."] = "empoweredloshre",
  ["bleeding from a slashed throat."] = "slashedthroat",
  ["bleeding profusely from a lacerated throat."] = "laceratedthroat",
  ["blind."] = "blindness",
  ["bound and tied."] = "bound",
  ["bound by chains of golden light."] = "lightbind",
  ["bound by tendrils of water."] = "waterbonds",
  ["breathless."] = "breathless",
  ["catching glimpses of hell."] = "hellsight",
  ["claustrophobic."] = "claustrophobia",
  ["completely petrified."] = "petrified",
  ["completely tongue tied."] = "tonguetied",
  ["confused."] = "confusion",
  ["constrained to war by the tales of woe."] = "woeconstrained",
  ["covered in a rime of frost."] = "icefisted",
  ["covered in viscous slime."] = "slimeobscure",
  ["cursed with a cold fate."] = "coldfate",
  ["cursed with the power of hecate."] = "hecatecurse",
  ["cut off from communication."] = "isolation",
  ["dazed."] = "dazed",
  ["dazzled."] = "dazzled",
  ["deaf."] = "deafness",
  ["demented."] = "dementia",
  ["depressed."] = "depression",
  ["desperately in love with $(gname$)."] = "lovers",
  ["devoid of senses."] = "blackout",
  ["diminished."] = "diminished",
  ["electrified by fulminous energy."] = "fulminated",
  ["elemental energy is converging upon you."] = "convergence",
  ["enduring a terrible pervasive silence."] = "silenced",
  ["ensorcelled."] = "ensorcelled",
  ["entangled in ropes."] = "entangled",
  ["entangled in strands of webbing."] = "webbed",
  ["extremely generous."] = "generosity",
  ["extremely oily."] = "slickness",
  ["feeling rather lethargic."] = "lethargy",
  ["feeling unnaturally tranquil."] = "pacified",
  ["frozen stiff."] = "frozen",
  ["going slowly insane."] = "shadowmadness",
  ["greatly inhibited by a recent surge of kai energy."] = "kaisurge",
  ["hallucinating."] = "hallucinations",
  ["has a dissonant nature."] = "dissonance",
  ["has a mangled head."] = "mangledhead",
  ["has a mangled left arm."] = "mangledleftarm",
  ["has a mangled left leg."] = "mangledleftleg",
  ["has a mangled right arm."] = "mangledrightarm",
  ["has a mangled right leg."] = "mangledrightleg",
  ["has a partially damaged head."] = "damagedhead",
  ["has a partially damaged left arm."] = "damagedleftarm",
  ["has a partially damaged left leg."] = "damagedleftleg",
  ["has a partially damaged right arm."] = "damagedrightarm",
  ["has a partially damaged right leg."] = "damagedrightleg",
  ["has a serious concussion."] = "concussion",
  ["has mild internal trauma."] = "mildtrauma",
  ["has serious internal trauma."] = "serioustrauma",
  ["hearing whispers of madness."] = "whisperingmadness",
  ["hindered by the forests."] = "hindered",
  ["horrifically scalded."] = "scalded",
  ["horrified."] = "horror",
  ["hypersomnic."] = "hypersomnia",
  ["impaled by a daegger."] = "daeggerimpale",
  ["impaled through the foot."] = "pinshot",
  ["impaled upon a blade."] = "impaled",
  ["impatient."] = "impatience",
  ["in an unnaturally deep sleep."] = "deepsleep",
  ["indifferent to the rage of battle"] = "indifference",
  ["inspired to great heights of loathing."] = "hatred",
  ["inspires disloyalty in those nearby."] = "disloyalty",
  ["labouring beneath the bane of life."] = "deathsickness",
  ["labouring under a terrible fever."] = "sandfever",
  ["losing the bond with the animal spirits."] = "selarnia",
  ["marked by the wrath of kkractle."] = "kkractlebrand",
  ["masochistic."] = "masochism",
  ["mentally disrupted."] = "disrupted",
  ["mindclamped."] = "mindclamp",
  ["moments from death."] = "latched",
  ["moving inevitably towards a grand finale."] = "crescendo",
  ["of a deadened mind."] = "deadening",
  ["of a muddled mind."] = "muddled",
  ["overcome by dizziness."] = "dizziness",
  ["pacified."] = "peace",
  ["paralysed."] = "paralysis",
  ["paranoid."] = "paranoia",
  ["phlogisticated."] = "phlogisticated",
  ["plagued by an insidious venom."] = "fratricide",
  ["plagued by endless song."] = "earworm",
  ["plagued by holy fires."] = "spiritburn",
  ["plagued by terrible guilt."] = "guilt",
  ["plagued by the rapid growth of a heartseed."] = "heartseed",
  ["plagued with a corruption of the mind."] = "mycalium",
  ["plagued with blood-fuelled flames."] = "bloodfire",
  ["ravaged in mind by psionic power."] = "mindravaged",
  ["reckless."] = "recklessness",
  ["reeling."] = "reeling",
  ["rendered entirely unable to communicate."] = "speechless",
  ["restricted by frozen bonds."] = "icebound",
  ["revealed by the power of a star sigil."] = "revealed",
  ["seated on the ground."] = "prone",
  ["sensitive to pain."] = "sensitivity",
  ["seriously dehydrated."] = "dehydrated",
  ["serving penance."] = "penitence",
  ["shimmering with a silvery radiance."] = "silver",
  ["shivering."] = "shivering",
  ["skin seared by solar energy."] = "solarburn",
  ["sleeping."] = "sleeping",
  ["soul seared by the might of kkractle."] = "cremated",
  ["stained by evil."] = "demonstain",
  ["stridulating."] = "stridulating",
  ["struggling to process edible curatives."] = "homunculusmercury",
  ["stuck in a feedback loop."] = "timeloop",
  ["succumbed to a love-wrought madness."] = "succumbed",
  ["suffering a crushed throat."] = "crushedthroat",
  ["suffering from $(type$) cracked ribs."] = "crackedribs",
  ["suffering from $(type$) grievous wounds."] = "grievouswounds",
  ["suffering from $(type$) skull fractures."] = "skullfractures",
  ["suffering from $(type$) stacks of exhaustion."] = "exhaustion",
  ["suffering from $(type$) torn tendons."] = "torntendons",
  ["suffering from $(type$) wrist fractures."] = "wristfractures",
  ["suffering from a calcifying ribcage."] = "calcifiedtorso",
  ["suffering from a calcifying skull."] = "calcifiedskull",
  ["suffering from a crippled hamstring."] = "hamstrung",
  ["suffering from a distorted perception of time."] = "timeflux",
  ["suffering from addiction."] = "addiction",
  ["suffering from amnesia."] = "amnesia",
  ["suffering from an unweaving body."] = "unweavingbody",
  ["suffering from an unweaving mind."] = "unweavingmind",
  ["suffering from an unweaving spirit."] = "unweavingspirit",
  ["suffering from corrupted humours."] = "corruption",
  ["suffering from encroaching frostbite."] = "frostbite",
  ["suffering from epilepsy."] = "epilepsy",
  ["suffering from extreme loss of vision."] = "trueblind",
  ["suffering from flushings."] = "flushings",
  ["suffering from horribly blistered skin."] = "blistered",
  ["suffering from hypothermia."] = "hypothermia",
  ["suffering from massive internal bleeding."] = "internalbleeding",
  ["suffering from tender skin."] = "tenderskin",
  ["suffering from the blood plague."] = "pyramides",
  ["suffering from voyria."] = "voyria",
  ["suffering the curse of retribution."] = "retribution",
  ["suffering under holy inquisition."] = "inquisition",
  ["suffering with every breath."] = "asphyxiating",
  ["suffused with an aura of fire."] = "flamefisted",
  ["suffused with the void."] = "voidfisted",
  ["surrounded by heightened tension."] = "tension",
  ["surrounded by the aura of justice."] = "justice",
  ["tangled up by a rope snare."] = "snared",
  ["the pressure surrounding you is $=(type$)."] = "pressure",
  ["tormented by a parasitic curse."] = "parasite",
  ["transfixed by the power of the accentato."] = "accentato",
  ["transfixed."] = "transfixation",
  ["treacherous."] = "betrayal",
  ["unable to parry due to being partially bound."] = "enmesh",
  ["unconscious."] = "unconsciousness",
  ["understanding the occult mysteries and nature of the universe as seen by $(gname$)."] = "enlightenment",
  ["unnaturally stupid."] = "stupidity",
  ["very lonely."] = "loneliness",
  ["violently ill."] = "nausea",
  ["vitiated by shin energy."] = "vitiated",
  ["vitiated by the power of the mannaz rune."] = "empoweredmannaz",
  ["vitrified."] = "vitrified",
  ["weakened in body."] = "degenerate",
  ["weakened in mind."] = {"deteriorate", "weakenedmind"},
  ["wearied in body."] = "weariness",
  ["wreathed in flailing vines."] = "vinewreathed",
  ["you are condemned to burn."] = "condemned",
  ["your brains have been scrambled by a great impact."] = "scrambledbrains",
  ["your choleric humour has been tempered a total of $=(type$) times."] = "temperedcholeric",
  ["your left arm is completely numb."] = "numbedleftarm",
  ["your melancholic humour has been tempered a total of $=(type$) times."] = "temperedmelancholic",
  ["your phlegmatic humour has been tempered a total of $=(type$) times."] = "temperedphlegmatic",
  ["your ribs are severely bruised."] = "bruisedribs",
  ["your right arm is completely numb."] = "numbedrightarm",
  ["your sanguine humour has been tempered a total of $=(type$) times."] = "temperedsanguine",
  ["your skin is secreting a vile slime."] = "rebbies",
}

-- TEMPLATE TEXTS (review 2026-12-16): 13 of the game's texts hold a placeholder (`$(type$)`, `$=(type$)`, `$(gname$)`)
-- where the answer prints a number or a name: "suffering from 2 cracked ribs." Each is matched by a pattern.
local DIAG_TEMPLATES = {}
for text, v in pairs(DIAG_TEXTS) do
  local pre, post = text:match("^(.-)%$=?%(%w+%$%)(.*)$")
  if pre then
    local function esc(x) return (x:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
    DIAG_TEMPLATES[#DIAG_TEMPLATES + 1] = { text = text, pat = "^" .. esc(pre) .. ".-" .. esc(post) .. "$", v = v }
  end
end

-- Wordings of the answer that AFFLICTION SHOW does not have, by hand. Of 2,541 answer rows (OURS, 12 raw wade records of 2026-12-21 to -24) the table above
-- did not know three: this one (3 times), the bleeding and the Eye of Proteus, which are no afflictions of ours.
local DIAG_ALSO = {
  ["sprawled on the ground."] = "prone",
}

-- The game's text (lower case) a row of the answer is, and its affliction name(s); nil for a row that is none.
function ataxia_diagnoseText(row)
  local v = DIAG_TEXTS[row] or DIAG_ALSO[row]
  if v then return row, v end
  for _, t in ipairs(DIAG_TEMPLATES) do
    if row:find(t.pat) then return t.text, t.v end
  end
  return nil
end

-- A copy, for the test that compares it with the game's records.
function ataxia_diagnoseTexts()
  local out = {}
  for k, v in pairs(DIAG_TEXTS) do out[k] = v end
  return out
end

-- Never hidden: 004 does not track them (gotAff, lostAff and afflictionList ignore them).
local IGNORE = { blindness = true, deafness = true, insomnia = true, deathsickness = true }
ataxia_PREDICT_MAX = 30 -- seconds a `curing predict` excuses the Remove of its name

local function nowT() return (getEpoch and getEpoch()) or os.time() end

local function held(name)
  local a = ataxia and ataxia.afflictions
  local v = a and a[name]
  if v == nil or v == false then return false end
  if type(v) == "number" then return v > 0 end
  return true
end

-- Did we predict `name` in the last ataxia_PREDICT_MAX s? `consume`: its Remove came, so the note goes.
local function predicted(name, consume)
  local P = ataxiaTemp and ataxiaTemp.predicted
  local at = P and tonumber(P[name])
  if not at then return false end
  local age = nowT() - at
  local live = age >= 0 and age <= ataxia_PREDICT_MAX
  if consume or not live then P[name] = nil end
  return live
end

-- EXCUSED REMOVES (review 2026-12-16): a name already taken off the count by its own line (the hobble and the
-- disloyal coward, unknown_checks/001 and 003), or one a DIAGNOSE answer named that we had predicted. Its Remove must
-- not lower the count a second time, however late it comes (a predict excuses only ataxia_PREDICT_MAX s): it stays
-- here until that Remove or the next DIAGNOSE answer.
local function excused()
  ataxiaTemp = ataxiaTemp or {}
  if type(ataxiaTemp.hiddenExcused) ~= "table" then ataxiaTemp.hiddenExcused = {} end
  return ataxiaTemp.hiddenExcused
end

-- A line shows that one hidden affliction is `name` (unknown_checks/001 and 003): one off the count, once while it
-- lasts. True when it lowered the count (the trigger then predicts it), else false and why not.
function ataxia_hiddenShown(name)
  local low = tostring(name):lower()
  local E = excused()
  if E[low] then return false, "already taken off the count" end
  if held(low) then return false, "we hold it: it was never hidden" end
  local a = ataxia and ataxia.afflictions
  local n = tonumber(a and a.unknown) or 0
  if n <= 0 then return false, "no hidden count to lower" end
  a.unknown = (n > 1) and (n - 1) or nil
  E[low] = nowT()
  return true
end

-- Every command we send (sysDataSendRequest): note a `curing predict <name>`.
function ataxia_hiddenSent(cmd)
  if type(cmd) ~= "string" then return end
  local name = cmd:lower():match("^%s*curing%s+predict%s+(%a+)")
  if not name then return end
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.predicted = ataxiaTemp.predicted or {}
  ataxiaTemp.predicted[name] = nowT()
end

-- A gmcp Remove of `name` (004 lostAff; `wasHeld` = our table held it before the Remove). True when it lowered the
-- hidden count, else false and why not.
function ataxia_hiddenRemoved(name, wasHeld)
  if type(name) ~= "string" then return false, "no name" end
  local low = name:lower()
  if ataxia_stackAff and ataxia_stackAff(low) then return false, "a stacking affliction: it comes with an Add" end
  if IGNORE[low] then return false, "not tracked" end
  if wasHeld then return false, "we held it" end
  local E = excused()
  if E[low] then
    E[low] = nil
    predicted(low, true)
    return false, "already taken off the count"
  end
  if predicted(low, true) then return false, "we predicted it" end
  local a = ataxia and ataxia.afflictions
  local n = tonumber(a and a.unknown) or 0
  if n <= 0 then return false, "no hidden count to lower" end
  a.unknown = (n > 1) and (n - 1) or nil
  return true
end

-- The end of a DIAGNOSE answer: `lines` are the rows after "You are:". Sets the hidden count to the afflictions
-- named there that we neither hold nor predicted, ends the round's wait (basher/001), writes one decision row.
-- Returns that count and their names.
function ataxia_diagnoseAnswer(lines)
  local seen, named, hidden = {}, 0, {}
  -- The answer starts the excused list again: what it names that we only predicted (its Remove will come and must
  -- not lower the new count); a name a line took off and the answer counts as hidden is lowered by its Remove.
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.hiddenExcused = {}
  local E = ataxiaTemp.hiddenExcused
  for _, l in ipairs(lines or {}) do
    local key, v = ataxia_diagnoseText(tostring(l):gsub("^%s+", ""):gsub("%s+$", ""):lower())
    if v and not seen[key] then
      seen[key] = true
      local names = type(v) == "table" and v or { v }
      local ign, known, pred = false, false, nil
      for _, n in ipairs(names) do
        if IGNORE[n] then ign = true end
        if held(n) then known = true elseif predicted(n) then known, pred = true, n end
      end
      if pred and not ign then E[pred] = nowT() end
      if not ign then
        named = named + 1
        if not known then hidden[#hidden + 1] = names[1] end
      end
    end
  end
  local a = ataxia and ataxia.afflictions
  if type(a) ~= "table" then return 0, hidden end
  local before = tonumber(a.unknown) or 0
  -- Under Truthseeker nothing is hidden, and the count stays empty (004 gotUnknownAff).
  local truth = ataxiaBasher_towerBoon and mnemTruthseeker == true and ataxiaBasher_towerBoon(mnemTruthseeker)
  local n = truth and 0 or #hidden
  a.unknown = (n > 0) and n or nil
  if ataxiaBasher_diagnoseAnswered then ataxiaBasher_diagnoseAnswered() end
  if ataxiaBasher_eqTaken then ataxiaBasher_eqTaken() end -- no piece of the class's round took it (basher/002 pieceDue)
  local swarm = ataxia.mnemosyne and ataxia.mnemosyne.swarm
  if swarm and swarm.onDiagnoseAnswer then pcall(swarm.onDiagnoseAnswer) end -- the end of a recovery waits for it (009)
  if ataxia_decision then
    ataxia_decision("diagnose", "answer", string.format("the game named %d afflictions, %d not in our table%s: hidden count %d -> %d",
      named, #hidden, (#hidden > 0) and (" (" .. table.concat(hidden, ", ") .. ")") or "", before, n))
  end
  if zgui and zgui.showAffs then pcall(zgui.showAffs) end
  return n, hidden
end

-- The answer's rows, one line at a time (the trigger "You are:", unknown_checks/007). It ends at "Equilibrium
-- used" (every one of 542 answers in our raw records, OURS) or at the prompt, and at most ataxia_DIAG_ANSWER_MAX rows.
ataxia_DIAG_ANSWER_MAX = 60
function ataxia_diagnoseBegin()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.diagAnswerLines = {}
  if tempLineTrigger then tempLineTrigger(1, 1, function() ataxia_diagnoseLine(line) end) end
end

function ataxia_diagnoseLine(l)
  local T = ataxiaTemp
  local rows = T and T.diagAnswerLines
  if not rows then return end
  local text = tostring(l or "")
  if (isPrompt and isPrompt()) or text:find("^Equilibrium used") then
    T.diagAnswerLines = nil
    return ataxia_diagnoseAnswer(rows)
  end
  rows[#rows + 1] = text
  if #rows >= ataxia_DIAG_ANSWER_MAX then
    T.diagAnswerLines = nil
    return ataxia_diagnoseAnswer(rows)
  end
  if tempLineTrigger then tempLineTrigger(1, 1, function() ataxia_diagnoseLine(line) end) end
end

ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.hiddenSendHandler and killAnonymousEventHandler then
  pcall(killAnonymousEventHandler, ataxiaTemp.hiddenSendHandler)
end
ataxiaTemp.hiddenSendHandler = nil
if registerAnonymousEventHandler then
  ataxiaTemp.hiddenSendHandler = registerAnonymousEventHandler("sysDataSendRequest",
    function(_, cmd) ataxia_hiddenSent(cmd) end)
end
