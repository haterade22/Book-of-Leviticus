--[[mudlet
type: script
name: Fresh Numbers
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- FRESH NUMBERS -- `levi stats [on|off|now]`: the measured numbers behind the boon screen, newer than the package's (v4.7.843; the plan:
-- docs/plans/player-data-pipeline.md, step 1). The package holds levi-stats.json; LEVI's public repository holds the newest one.
--
-- ONE FILE COMES IN, NOTHING GOES OUT: a plain read of a public address, at most once a day, a minute after a start of Mudlet, and only for a player who
-- has no analysis of their own (mnemosyne/020 R.insights). The first time LEVI says so and waits another minute, so `levi stats off` can come first.
-- Off ends it; the file that is here stays in use.
-- The file is data: parsed as JSON, never run. It is checked in a file beside the one in use, and takes its place only when it is good and newer.

ataxiaStats = ataxiaStats or {}
local D = ataxiaStats

D.URL = "https://raw.githubusercontent.com/haterade22/Book-of-Leviticus/main/data/levi-stats.json"
D.EVERY = 24 * 3600 -- seconds between two reads (os.time: it must hold over a restart)
D.WAIT = 60         -- seconds after the load: the login comes first; and after the notice

local function say(text)
  if leviEcho then leviEcho("update", text) elseif ataxiaEcho then ataxiaEcho(text) end
end
local function note(why)
  if ataxia_decision then ataxia_decision("wades", "hold", "newer numbers: " .. why) end
end
-- `ataxia.settings.stats = { on = false | nil, at = os.time() of the last read, told = true after the notice }`, saved.
local function cfg()
  if not (ataxia and type(ataxia.settings) == "table") then return nil end
  if type(ataxia.settings.stats) ~= "table" then ataxia.settings.stats = {} end
  return ataxia.settings.stats
end
local function save() if ataxia_saveSettings then pcall(ataxia_saveSettings, false, { keepNdb = true }) end end

local WHERE = "LEVI reads one file of numbers from its public GitHub page, at most once a day when Mudlet starts. It sends nothing about you; GitHub sees your "
  .. "internet address, as each web page does."
local function part() return ataxiaWades.dir() .. "/levi-stats.part" end
local function same(a, b) return tostring(a):gsub("\\", "/") == tostring(b):gsub("\\", "/") end

-- Starts one read. True, or nil and why not. `asked`: the player typed it, so the answer is said and the day's wait does not count.
function D.check(asked)
  local c = cfg()
  if not c then return nil, "your settings are not loaded yet" end
  if not (ataxiaWades and ataxiaWades.readStats) then return nil, "mnemosyne/020 is not loaded" end
  if c.on == false and not asked then return nil, "levi stats is off" end
  if ataxiaWades.insightsSource() == "own" then return nil, "you have an analysis of your own" end
  if not downloadFile then return nil, "this Mudlet cannot download" end
  local ago = os.time() - (tonumber(c.at) or 0)
  if not asked and ago >= 0 and ago < D.EVERY then return nil, "read " .. math.floor(ago / 3600) .. " h ago" end
  if not asked and not c.told then
    c.told = true
    save()
    say("The boon screen uses numbers that the LEVI team measured. " .. WHERE .. " It begins in a minute: <white>levi stats off<reset> stops it.")
    if tempTimer then tempTimer(D.WAIT, function() D.check() end) end
    return nil, "the notice comes first"
  end
  c.at = os.time()
  save()
  D.asked = asked and true or nil
  if lfs and lfs.mkdir then pcall(lfs.mkdir, ataxiaWades.dir()) end
  local ok, err = downloadFile(part(), D.URL)
  if not ok and err then return nil, tostring(err) end -- an old Mudlet returns nothing at all: that is no refusal
  return true
end

local function finish(text, why)
  local asked = D.asked
  D.asked = nil
  if asked then say(text) else note(why or text) end
end

function D.onDone(_, path)
  if not (ataxiaWades and ataxiaWades.readStats) or not same(path, part()) then return end
  if not D.asked and (cfg() or {}).on == false then os.remove(part()) return end -- switched off while it came
  local new, why = ataxiaWades.readStats(part())
  if not new then
    os.remove(part())
    return finish("<indian_red>FAILED<reset> -- the file is not usable: " .. tostring(why or "it is not there") .. ".", "ignored: " .. tostring(why))
  end
  local have = ataxiaWades.teamStats()
  if have and tostring(have.made) >= new.made then
    os.remove(part())
    return finish("nothing newer: yours are of " .. tostring(have.made) .. ".", "nothing newer")
  end
  -- Windows does not rename over a file, and a scanner can hold the new one: the old one steps aside and comes back when the swap fails.
  local use, old = ataxiaWades.fresh(), ataxiaWades.fresh() .. ".old"
  os.remove(old)
  os.rename(use, old)
  local ok, err = os.rename(part(), use)
  if not ok then
    os.rename(old, use)
    os.remove(part())
    return finish("<indian_red>FAILED<reset> -- cannot write the file: " .. tostring(err), "not written: " .. tostring(err))
  end
  os.remove(old)
  ataxiaWades.forgetInsights()
  D.asked = nil
  say(string.format("<green>NEWER NUMBERS<reset> -- from %d wades of the LEVI team, %s. The boon screen uses them. <white>levi stats off<reset> stops this.",
    tonumber(new.wades) or 0, new.made))
end

function D.onError(_, err, path) -- Mudlet passes the error, then the local file
  if not (ataxiaWades and ataxiaWades.dir) or not same(path, part()) then return end
  os.remove(part())
  if cfg() then cfg().at = nil end -- the next start tries again
  finish("<indian_red>FAILED<reset> -- not downloaded: " .. tostring(err), "not downloaded: " .. tostring(err))
end

function D.command(arg)
  local c = cfg()
  if not c then return say("<indian_red>not yet<reset> -- your settings are not loaded. Type it again after the login.") end
  if arg == "on" or arg == "off" then
    c.on = nil
    if arg == "off" then c.on = false end
    save()
    if arg == "off" then return say("<indian_red>off<reset> -- LEVI downloads no numbers; what is here stays in use. <white>levi stats on<reset> changes it.") end
    c.told = true -- WHERE is said here
    if not (ataxiaWades and ataxiaWades.insightsSource and ataxiaWades.insightsSource() == "own") then say("<green>ON<reset> -- " .. WHERE) end
  end
  if arg == "on" or arg == "now" then
    local ok, why = D.check(true)
    return say(ok and "looking for newer numbers ..." or ("nothing to do: " .. tostring(why) .. "."))
  end
  local src = ataxiaWades and ataxiaWades.insightsSource and ataxiaWades.insightsSource()
  local i = ataxiaWades and ataxiaWades.insights and ataxiaWades.insights() or {}
  say(src == "own" and "the boon screen uses the analysis of your own wades."
    or src and string.format("the boon screen uses the numbers of the LEVI team: %d wades, %s.", tonumber(i.wades) or 0, tostring(i.made))
    or "no numbers here: the boon screen uses the rules alone.")
  if src == "own" then return end -- LEVI never looks for newer ones then
  say(c.on == false and "Looking for newer ones is <indian_red>off<reset>: <white>levi stats on<reset>."
    or WHERE .. " <white>levi stats now<reset>, <white>levi stats off<reset>.")
end

ataxiaTemp = ataxiaTemp or {}
for _, h in ipairs(type(ataxiaTemp.statsHandlers) == "table" and ataxiaTemp.statsHandlers or {}) do pcall(killAnonymousEventHandler, h) end
ataxiaTemp.statsHandlers = {
  registerAnonymousEventHandler("sysDownloadDone", function(...) ataxiaStats.onDone(...) end),
  registerAnonymousEventHandler("sysDownloadError", function(...) ataxiaStats.onError(...) end),
  registerAnonymousEventHandler("ataxia system loaded", function()
    if tempTimer then tempTimer(ataxiaStats.WAIT, function() ataxiaStats.check() end) end
  end),
}
