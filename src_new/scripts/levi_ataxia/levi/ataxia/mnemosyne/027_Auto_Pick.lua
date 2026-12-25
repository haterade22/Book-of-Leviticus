--[[mudlet
type: script
name: Auto Pick
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    ============================================================================
    AUTOPICK: claim the advisor's RECOMMEND on a boon screen by itself (`mnem autopick`, OFF by default)
    ============================================================================
    The maintainer, 2026-12-17: "what is the command to have wades go on automatically (boon selection, etc?)",
    then "build the autopick and keep it off by default". Until then the package never claimed a boon by itself,
    but for the death cape's pick (021), which claims only to keep the cape's stack.

    THE CAPE'S PICK IS THE BACKSTOP (v4.7.857). It owned the screen while its timer ran, so a screen with a stack waited until 60 s
    before the reset: 22 minutes of a wade of 74 (OURS, 2026-12-24). That wait gives a player time to read; with autopick on nobody
    reads, and an early claim leaves more of the stack. So a clean RECOMMEND is claimed at once, and that claim ends the cape's
    timer (021 C.onClaimSent). On a screen that autopick leaves, the timer still runs and the cape claims as before.
    One screen keeps the wait: a red alarm (no food, a cure that is out) asks for WADE STILL, which works only until the claim.

    OFF BY DEFAULT. `ataxia.settings.mnemAutoPick` is true only when the player types `mnem autopick on`; nil (every
    save that exists, every new install) and false are off. No migration turns it on.

    THE CLAIM. The advisor (014 M.offerSummary) prints its block and calls A.onAdvice with the ranked offer. One tick
    later (so that a trigger that is still running, as 130's second pick with the cape's re-arm after it, finishes first)
    A.decide sends ONE `boon claim <the RECOMMEND>` through the BOON CLAIM alias: the path, the resolution and the
    answers of a claim by hand (004 M.onBoonClaim). The RECOMMEND is 014 M.recommendOf on the advisor's own ranking:
    the maintainer's order as the advisor applies it (bands or today's sort, Star of Winter, the health anchors); no
    ranking of our own.

    IT WAITS, with one line "autopick waits: <reason>" and one decision row (system "autopick") for each reason, when:
      * a fight is on: a hit on us less than FIGHT_QUIET s ago (basher/003 bashStats.lastIncomingAt, our own bleeding
        is not a hit). This one passes by itself: the screen is looked at again every RECHECK s while it is open;
      * no clean RECOMMEND: every option blocked (a conflict, inert, band 0) or redundant;
      * a permanent harm in the RECOMMEND (014 M.harmOf: the rule of every automatic claim, 2026-12-09);
      * the advisor is not confident: the RECOMMEND has no description (its score is partly a guess; Restoration
        needs none), or it ties with the next option (the same band and inner points, or the same score in
        today's sort: the advisor's order is then the alphabet);
      * the RECOMMEND is not an option of the open screen.

    A REROLL FIRST (v4.7.832, the maintainer 2026-12-23: "IF we dont have good boons try a boon reroll"). When the advisor
    says that the set is weak (014 M.rerollAdvice, ranked.reroll), `boon reroll` goes instead of a claim or a wait, also on
    the second pick of a boss screen. The new set is a new screen with the same pick number. No new screen in REROLL_WAIT s,
    or "You have no boon rerolls remaining." (170): the set that stands is decided as before.

    THE FIRST SHRINE (v4.7.834, the maintainer 2026-12-23: "the first shrine needs to be always taken"). While we are nobody's avatar in this climb,
    `shrine sanctify` goes one tick after its preview was read (004 M._shrineDecide). Left to the player, with one line: a second shrine (it would
    replace the avatar and its boons), a shrine with a boon that endangers us, and one whose boons were not read.

    ONE CLAIM A PICK. A screen gets one claim; a second pick of the same screen ("Claim another boon.", trigger 130)
    is the game's own request and gets one more. A claim by hand or by the cape ends the screen for autopick. The
    claim is stamped on the game's answer, not the send: "A fulgent eddy falls still." (077, or no answer in 4 s,
    which 004 counts too) makes it claimed; "No such echo of power lingers for you to claim." (126) ends autopick's
    part in that screen with one line, and nothing is sent again.
    Session state: ataxiaTemp.autoPick. Evidence of the answer lines: kb/raw/live/boon_claim_refused_2026-12-03.txt.
    ============================================================================
]]--

ataxiaAutoPick = ataxiaAutoPick or {}
local A = ataxiaAutoPick

A.FIGHT_QUIET = 5   -- s since the last hit on us before a claim (a denizen hits more often than this)
A.REROLL_WAIT = 4   -- s for the new set after BOON REROLL (OURS: under 0.5 s)
A.RECHECK = 5       -- s between looks at a screen that waits on a fight

local function now() return (getEpoch and getEpoch()) or os.time() end
local function MN() return ataxia and ataxia.mnemosyne end

function A.on()
  return type(ataxia) == "table" and type(ataxia.settings) == "table" and ataxia.settings.mnemAutoPick == true
end

-- Session state: never saved.
function A.st()
  ataxiaTemp = ataxiaTemp or {}
  local s = ataxiaTemp.autoPick
  if type(s) ~= "table" then s = { screens = 0, claims = 0 }; ataxiaTemp.autoPick = s end
  return s
end

local function say(text)
  local M = MN()
  if M and M.echo then M.echo(text) elseif ataxiaEcho then ataxiaEcho(text) end
end

local function row(action, why)
  if ataxia_decision then ataxia_decision("autopick", action, why) end
end

local function baseName(n)
  local M = MN()
  return (M and M._baseBoonName and M._baseBoonName(n)) or n
end

local function names(list)
  local out = {}
  for _, b in ipairs(type(list) == "table" and list or {}) do
    local n = type(b) == "table" and b.name or b
    if type(n) == "string" and n ~= "" then out[#out + 1] = n end
  end
  return out
end

local function inTower()
  local M = MN()
  return (ataxiaBasher and ataxiaBasher.inMnemosyne) or (M and M._inRun and M._inRun()) or false
end

function A._killTimer()
  local s = A.st()
  if s.timer then
    if killTimer then pcall(killTimer, s.timer) end
    s.timer = nil
  end
end

-- ---------------------------------------------------------------------------
-- The screen: opened by 004's offer capture, closed by a claim's answer or an edge of the run
-- ---------------------------------------------------------------------------

-- 004 onBoonsOffered (the capture's end): the options are read. A re-print of the open screen is the same screen.
function A.onScreen(list)
  if not inTower() then return nil end
  local s = A.st()
  local offered = names(list)
  if #offered == 0 then return nil end
  local sc = s.screen
  local M = MN()
  if sc and sc.open and M and M._sameOffer and M._sameOffer(sc.names, offered) then return sc end
  A._killTimer()
  s.screens = s.screens + 1
  local pick = (sc and sc.open and sc.state == "rerolling" and sc.pick) or 1
  s.screen = { n = s.screens, open = true, names = offered, pick = pick, state = "open" }
  return s.screen
end

function A.screenGone(why)
  A._killTimer()
  local sc = A.st().screen
  if sc and sc.open then sc.open, sc.goneWhy = false, why end
end

-- 014 M.offerSummary, after its block: the advice for `list`. `opts.secondPick`: the game asked for another claim on the
-- same screen (trigger 130), and `list` holds the options left.
function A.onAdvice(list, opts, ranked)
  if opts and opts.noRecord then return nil, "mnem advise" end -- by hand, after the screen: never a claim
  local s = A.st()
  local sc = s.screen
  if opts and opts.secondPick then
    if not (sc and sc.state == "claimed" and sc.goneWhy == "claimed") then
      return nil, "a second pick with no claimed screen"
    end
    sc.open, sc.goneWhy, sc.state, sc.said, sc.auto = true, nil, "open", nil, nil
    sc.names, sc.pick = names(list), (sc.pick or 1) + 1
  end
  if not (sc and sc.open) then return nil, "no boon screen is open" end
  local M = MN()
  -- A summary of another screen (it is a timer: one made before a BOON REROLL can come after the new screen).
  if not (M and M._sameOffer and M._sameOffer(sc.names, list)) then
    if A.on() then row("hold", "advice for another screen than the open one: nothing to do") end
    return nil, "advice for another screen"
  end
  -- Kept also while off: `mnem autopick on` at this screen decides from it.
  sc.ranked, sc.bands = ranked, (M._lastAdvice and M._lastAdvice.bands) and true or false
  if not A.on() then return nil, "autopick is off" end
  if tempTimer then
    tempTimer(0, function() A.decide("the advisor") end)
    return "later"
  end
  return A.decide("the advisor")
end

-- ---------------------------------------------------------------------------
-- The decision
-- ---------------------------------------------------------------------------

-- The death cape's pick waits on the open screen: its timer is armed (021 C.plan).
local function capeWaits()
  local C = ataxiaCape
  local cs = C and C.st and C.st()
  return cs and cs.timer ~= nil and cs.screen and cs.screen.open and true or false
end

-- A hit on us within FIGHT_QUIET s: seconds since, or nil.
-- NO DENIZEN HERE, NO FIGHT (2026-12-21). The screen opens in the holding room or after the wave's last kill, and the last hit
-- on us came less than 5 s before: 8 screens of 40 then waited out FIGHT_QUIET and one RECHECK on top (9 to 12 s against the
-- 4 s the advisor itself waits for the rows, OURS). With the room's denizen count at 0 nothing is left to hit us, so the
-- quiet is not waited for. Count unknown (the explorer is not loaded): the old rule.
local function noDenizenHere()
  local M = MN()
  if not (M and M._denizenCount) then return false end
  local ok, n = pcall(M._denizenCount)
  return ok and tonumber(n) == 0
end

local function fightOn()
  local at = tonumber(bashStats and bashStats.lastIncomingAt)
  if not at then return nil end
  if noDenizenHere() then return nil end
  local since = now() - at
  if since >= 0 and since < A.FIGHT_QUIET then return since end
  return nil
end

local function anchored(r)
  if r.topTier then return true end
  for _, p in ipairs(type(r.parts) == "table" and r.parts or {}) do
    if type(p.why) == "string" and p.why:find("^top tier:") then return true end
  end
  return false
end

-- Why the advisor is not sure of its RECOMMEND, or nil. Only what it already computed.
function A.unsure(best, second, bands)
  if not best.restore and (type(best.desc) ~= "string" or best.desc == "") then
    return "no description of " .. best.name .. ": its score is partly a guess"
  end
  if second and not second.blocked and not second.redundant then
    if bands and best.band and best.band == second.band
        and (best.pairInner or best.inner) == (second.pairInner or second.inner) then
      return "a tie: " .. best.name .. " and " .. second.name .. " are level in band " .. tostring(best.band)
    end
    if not bands and best.score == second.score and anchored(best) == anchored(second) then
      return "a tie: " .. best.name .. " and " .. second.name .. " both score " .. tostring(best.score)
    end
  end
  return nil
end

-- What the claim line says: the advisor's own reasons, and the band.
local function because(best, bands)
  local M = MN()
  local parts = (M and M.reasonOrder) and M.reasonOrder(best.parts) or {}
  local out = {}
  for i = 1, math.min(3, #parts) do out[#out + 1] = tostring(parts[i].why) end
  local text = (#out > 0) and table.concat(out, "; ") or "the advisor's top option"
  if bands and best.band then
    text = text .. " (band " .. tostring(best.band) .. ((M and M.bandName) and (" " .. M.bandName(best.band)) or "") .. ")"
  else
    text = text .. " (score " .. tostring(best.score) .. ")"
  end
  return text
end

-- The boon screen shows a red alarm: 014 M.foodBanner (food), 029 (a cure with nothing left). Each says "Type WADE STILL".
-- A pass-out counts for the rest of the climb, as in the banner: rare (OURS: none in the 13 raw wade records of 2026-12-21 to 24).
local function redAlarm()
  local M, W = MN(), ataxiaCureWatch
  if M and M.foodBannerFacts and M.foodBannerFacts() then return "food" end
  for _, f in ipairs(W and W.facts and W.facts() or {}) do if f.n == 0 then return "no " .. tostring(f.fluid) end end
end

-- The death cape's stack ends soon: its claim must not wait for a new set.
local function capeHurries()
  if not capeWaits() then return false end
  local C = ataxiaCape
  local left = C.secondsLeft and C.secondsLeft()
  return left ~= nil and left < (C.margin and C.margin() or 60)
end

-- BOON REROLL for a weak set. True when it went out.
function A.reroll(sc)
  local ranked = sc.ranked
  if sc.noReroll or type(ranked) ~= "table" or not ranked.reroll then return false, "the set stays" end
  if fightOn() then return false, "a fight is on" end
  if capeHurries() then return false, "the cape's stack ends soon" end
  sc.state, sc.said = "rerolling", nil
  local why = tostring(ranked.rerollWhy)
  row("boon reroll", why)
  say("<gold>AUTOPICK<reset>: <white>boon reroll<reset> -- " .. why .. ".")
  if tempTimer then
    A.st().timer = tempTimer(A.REROLL_WAIT, function() A.st().timer = nil; A.rerollFailed(sc, "no new set in " .. A.REROLL_WAIT .. " s") end)
  end
  send("boon reroll", false)
  return true
end

-- The set that stands is decided with no other reroll.
function A.rerollFailed(sc, why)
  if not (sc and sc == A.st().screen and sc.open and sc.state == "rerolling") then return false, "no reroll waits" end
  sc.state, sc.noReroll = "open", true
  row("hold", "no reroll: " .. why)
  return A.decide("the reroll did not come")
end

function A.onRerollRefused() return A.rerollFailed(A.st().screen, "the game says that none is left") end

-- Decide for the open screen: claim, or wait with the reason. Returns "claimed" and the name, or false and the reason.
function A.decide(why)
  local s = A.st()
  local sc = s.screen
  if sc and sc.open and sc.state == "rerolling" then return false, "a reroll waits for its new set" end -- its timer stays
  A._killTimer()
  if not (sc and sc.open) then return false, "no boon screen is open" end
  if not A.on() then return false, "autopick is off" end
  if not inTower() then return false, "not in the tower" end
  -- `key`: what makes two waits the same one (a fight's seconds change at each look; its line is said once).
  local function wait(reason, again, key)
    if sc.said ~= (key or reason) then
      sc.said = key or reason
      row("hold", "waits (" .. tostring(why) .. "): " .. reason)
      say("<grey>autopick waits: " .. reason .. "<reset>")
    end
    if again and tempTimer then
      s.timer = tempTimer(A.RECHECK, function()
        A.st().timer = nil
        A.decide("a look again")
      end)
    end
    return false, reason
  end
  if sc.state == "sent" or sc.state == "sending" then return wait("our claim of " .. tostring(sc.auto) .. " waits for the game's answer") end
  if sc.state == "other" then return wait("a claim was already sent for this screen (" .. tostring(sc.other) .. ")") end
  if sc.state == "refused" then return wait("the game refused our claim of " .. tostring(sc.auto) .. " on this screen") end
  if sc.state ~= "open" then return false, "screen " .. tostring(sc.state) end
  if A.reroll(sc) then return "rerolled" end
  local alarm = capeWaits() and redAlarm()
  if alarm then return wait("the red alarm (" .. alarm .. "): time for WADE STILL, and the death cape's pick claims later", true) end
  local hit = fightOn()
  if hit then return wait(string.format("a fight is on (a hit on us %.1f s ago)", hit), true, "a fight is on") end
  local M = MN()
  local ranked = sc.ranked
  if not (M and M.recommendOf and type(ranked) == "table" and #ranked > 0) then return wait("the advisor has not ranked this screen") end
  local best, second, allBlocked = M.recommendOf(ranked)
  if not best then return wait("nothing on the screen to rank") end
  if allBlocked then
    return wait("no clean RECOMMEND (" .. tostring(best.blocked or (best.redundant and ("redundant: " .. best.redundant))
      or "every option has a problem") .. ")")
  end
  local harm = M.harmOf and M.harmOf(best)
  if harm then return wait("the RECOMMEND " .. best.name .. " costs a permanent harm (" .. harm .. "): claim one by hand") end
  local unsure = A.unsure(best, second, sc.bands)
  if unsure then return wait("the advisor is not sure -- " .. unsure) end
  local onScreen = false
  for _, n in ipairs(sc.names) do if baseName(n) == baseName(best.name) then onScreen = true end end
  if not onScreen then return wait("the RECOMMEND " .. best.name .. " is not an option of the open screen") end

  local reason = because(best, sc.bands)
  sc.state, sc.auto, sc.said, sc.why = "sending", best.name, nil, reason
  row("boon claim " .. best.name, "the RECOMMEND" .. ((sc.pick or 1) > 1 and " of the options left" or "") .. ": " .. reason)
  say("<gold>AUTOPICK<reset>: claims <white>" .. best.name .. "<reset> -- " .. reason .. ".")
  if expandAlias then expandAlias("boon claim " .. best.name, false) end
  if sc.state == "sending" then sc.state = "sent" end -- the alias did not reach 004 (it is not loaded): it went out anyway
  return "claimed", best.name
end

-- ---------------------------------------------------------------------------
-- The shrine (004 M._shrineDecide)
-- ---------------------------------------------------------------------------
function A.onShrine(shrine, danger, avatar)
  if type(shrine) ~= "table" then return false, "no shrine" end
  shrine.advice = { danger = danger, avatar = avatar } -- kept while off: `mnem autopick on` at this shrine decides from it
  if not A.on() then return false, "autopick is off" end
  if tempTimer then
    tempTimer(0, function() A.decideShrine(shrine) end)
    return "later"
  end
  return A.decideShrine(shrine)
end

function A.decideShrine(shrine)
  if not A.on() then return false, "autopick is off" end
  if type(shrine) ~= "table" or not shrine.advice or (ataxiaTemp and ataxiaTemp.mnemShrine) ~= shrine then return false, "the shrine is gone" end
  if shrine.sanctified or shrine.sent then return false, "already sanctified" end
  local function wait(reason, again)
    if shrine.said ~= reason then
      shrine.said = reason
      row("hold", "waits at the shrine: " .. reason)
      say("<grey>autopick waits at the shrine: " .. reason .. "<reset>")
    end
    if again and tempTimer then tempTimer(A.RECHECK, function() A.decideShrine(shrine) end) end
    return false, reason
  end
  if not inTower() then return wait("LEVI does not know that you are in the tower: choose by hand") end
  if shrine.old then return wait("the next ripple has begun: choose by hand") end
  local o = shrine.advice
  if o.danger then return wait(o.danger .. ": SHRINE SANCTIFY or SHRINE REBUKE by hand") end
  -- Asked again now: a claim list or a ripple line can have come since the preview.
  local M = MN()
  local avatar, later = o.avatar or M._avatar(), M._notFirstShrine()
  if avatar then return wait("you are the avatar of " .. avatar .. ", and SANCTIFY replaces that: choose by hand") end
  if later then return wait(later .. ": SHRINE SANCTIFY by hand if you are none") end
  if fightOn() then return wait("a fight is on", true) end
  shrine.sent = true
  row("shrine sanctify", "the first shrine: the next one comes 25 ripples later")
  say("<gold>AUTOPICK<reset>: <white>shrine sanctify<reset> -- the first shrine" .. (shrine.god and (", to " .. shrine.god) or "") .. ".")
  send("shrine sanctify", false)
  if tempTimer then
    tempTimer(A.REROLL_WAIT, function()
      if (ataxiaTemp and ataxiaTemp.mnemShrine) ~= shrine or shrine.sanctified then return end
      row("hold", "no answer to shrine sanctify in " .. A.REROLL_WAIT .. " s")
      say("<indian_red>AUTOPICK<reset>: the game did not answer SHRINE SANCTIFY. Choose by hand.")
    end)
  end
  return "sanctified"
end

-- ---------------------------------------------------------------------------
-- The claim's answers (004)
-- ---------------------------------------------------------------------------

-- 004 onBoonClaim: a claim goes out, ours or another's (by hand, the cape).
function A.onClaimSent(text)
  local sc = A.st().screen
  if not (sc and sc.open) then return end
  if sc.state == "sending" then sc.state = "sent"; return end
  -- Also while a reroll waits: its timer would send a second claim before the answer to this one (v4.7.857).
  if sc.state == "open" or sc.state == "rerolling" then
    A._killTimer()
    sc.state, sc.other = "other", tostring(text)
    -- The row only while autopick is on (review LOW): off, a claim by hand is no decision of ours.
    if A.on() then row("hold", "a claim that is not ours went out (" .. tostring(text) .. "): autopick leaves this screen") end
  end
end

-- 004 onBoonClaimConfirmed, and a claim that 004 counts with no answer. The game's line makes ours a claim.
function A.onClaimed()
  local s = A.st()
  local sc = s.screen
  if not (sc and sc.open) then return end
  A._killTimer()
  if sc.state == "sent" then
    sc.state = "claimed"
    s.claims = s.claims + 1
    s.last = sc.auto
    row("hold", "claimed " .. tostring(sc.auto) .. ": the game confirmed it")
  end
  sc.open, sc.goneWhy = false, "claimed"
end

-- 004 onBoonClaimRefused: the screen stays open. Ours is not sent again.
function A.onClaimRefused(text)
  local sc = A.st().screen
  if not (sc and sc.open) then return end
  if sc.state == "sent" and type(text) == "string" and baseName(text):lower() == baseName(tostring(sc.auto)):lower() then
    sc.state = "refused"
    row("hold", "the game refused our claim of " .. tostring(sc.auto) .. ": autopick leaves this screen")
    say("<indian_red>AUTOPICK<reset>: the game refused the claim of <white>" .. tostring(sc.auto)
      .. "<reset> -- nothing more on this screen. Claim one by hand.")
  end
end

-- ---------------------------------------------------------------------------
-- `mnem autopick [on|off]`
-- ---------------------------------------------------------------------------
function A.statusLine()
  local s = A.st()
  return (A.on() and "<green>ON" or "<grey>off") .. "<reset>"
    .. (s.claims > 0 and (" <grey>(" .. s.claims .. " claimed this session, last " .. tostring(s.last) .. ")<reset>") or "")
end

function A.status()
  say("<gold>autopick<reset>: " .. A.statusLine() .. " -- claims the advisor's RECOMMEND on each boon screen, and sanctifies the first shrine (off by default).")
  local sc = A.st().screen
  if sc and sc.open then
    cecho("\n  <NavajoWhite>open screen: " .. table.concat(sc.names, ", ") .. " <grey>(" .. sc.state
      .. (sc.said and ("; waits: " .. sc.said) or "") .. ")<reset>")
  end
end

function A.command(arg)
  arg = tostring(arg or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
  if arg == "" or arg == "status" then return A.status() end
  if arg ~= "on" and arg ~= "off" then return say("Usage: <a_darkmagenta>mnem autopick [on|off]<reset>") end
  ataxia = ataxia or {}
  ataxia.settings = ataxia.settings or {}
  ataxia.settings.mnemAutoPick = (arg == "on")
  if ataxia_saveSettings then pcall(ataxia_saveSettings, false) end
  row("hold", "autopick " .. arg .. " (by hand)")
  say("autopick " .. (arg == "on" and "<green>ON" or "<grey>off") .. "<reset>.")
  local sc = A.st().screen
  if arg == "off" then
    A._killTimer()
    if sc and sc.state == "rerolling" then sc.state, sc.noReroll = "open", true end
    return
  end
  -- On at an open screen that the advisor has ranked: decide now.
  if sc and sc.open and sc.ranked and inTower() then A.decide("autopick on") end
  if ataxiaTemp and ataxiaTemp.mnemShrine then A.decideShrine(ataxiaTemp.mnemShrine) end
end

if registerNamedEventHandler then
  registerNamedEventHandler("LEVI autopick", "left", "mnemosyne left", function() A.screenGone("left the tower") end)
end
