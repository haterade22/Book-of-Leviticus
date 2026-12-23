--[[mudlet
type: script
name: Outrifting Functions
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Gmcp Related
- Rift
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--What we carry. An import while connected runs this file again and must keep the count: 0 took the same amount out once more.
local kept = ataxiaTemp.outrifted
ataxiaTemp.outrifted = {
	antimony = 0,
	argentum = 0,
	arsenic = 0,
	ash = 0,
	aurum = 0,
	azurite = 0,
	bayberry = 0,
	bellwort = 0,
	bisemutum = 0,
	bloodroot = 0,
	calamine = 0,
	calcite = 0,
	cinnabar = 0,
	cohosh = 0,
	cuprum = 0,
	dolomite = 0,
	echinacea = 0,
	elm = 0,
	ferrum = 0,
	ginger = 0,
	ginseng = 0,
	goldenseal = 0,
	gypsum = 0,
	hawthorn = 0,
	irid = 0,
	kelp = 0,
	kola = 0,
	lobelia = 0,
	magnesium = 0,
	malachite = 0,
	myrrh = 0,
	pear = 0,
	plumbum = 0,
	potash = 0,
	quartz = 0,
	quicksilver = 0,
	realgar = 0,
	sileris = 0,
	skullcap = 0,
	stannum = 0,
	valerian = 0,
}
if type(kept) == "table" then
	for herb in pairs(ataxiaTemp.outrifted) do ataxiaTemp.outrifted[herb] = kept[herb] or 0 end
end

--parsing function for extracting herb names
-- The herb or mineral that a text names, as a whole word (also with a plural s), or false. Until v4.7.811 a part of a word counted:
-- a spear in our hands was a pear, a sash an ash.
function returnHerbName(s)
	if type(s) ~= "string" then return false end
	for word in s:lower():gmatch("%a+") do
		if ataxiaTemp.outrifted[word] then return word end
		local one = word:match("^(%a+)s$")
		if one and ataxiaTemp.outrifted[one] then return one end
	end
	return false
end

--get a number from a string
function extractNumberFromString(s)
	return tonumber(string.match(s, "(%d+)"))
end

-- THE RIFT HAS NONE: "You have no kelp stored in the Rift." (trigger clean-up/017). Without this the same OUTR went out again every
-- two seconds for as long as the rift was empty. It is asked again after RIFT_EMPTY seconds, when some is stored (clean-up/006),
-- and after an INR ALL or a login (ataxia_resetOutrifted).
local RIFT_EMPTY = 300
function ataxia_riftEmpty(herb)
	if not (ataxiaTemp.keepout and ataxiaTemp.keepout[herb]) then return end
	ataxiaTemp.riftEmpty = ataxiaTemp.riftEmpty or {}
	if not ataxiaTemp.riftEmpty[herb] then
		ataxiaEcho("No "..herb.." in your rift to carry. Asked again in "..(RIFT_EMPTY / 60).." minutes, or when you store some.")
	end
	ataxiaTemp.riftEmpty[herb] = getEpoch()
end

function ataxia_riftStored(herb)
	if ataxiaTemp.riftEmpty then ataxiaTemp.riftEmpty[herb] = nil end
end

local function riftHasNone(herb)
	local at = ataxiaTemp.riftEmpty and ataxiaTemp.riftEmpty[herb]
	return at ~= nil and getEpoch() - at < RIFT_EMPTY
end

function ataxia_precacheQueue()		
	if canOutrift() and not ataxiaTemp.outriftTimer then
		if ataxiaTemp.outriftTimer then killTimer(ataxiaTemp.outriftTimer) end
		ataxiaTemp.outriftTimer = tempTimer(2, [[ataxiaTemp.outriftTimer = nil]])
		for h, n in pairs(ataxiaTemp.outrifted) do
			if ataxiaTemp.keepout[h] and n < ataxiaTemp.keepout[h] and not riftHasNone(h) then
				sendToOutrift(h, ataxiaTemp.keepout[h] - n)
			end
		end
	end
end

function sendToOutrift(herb, num)
	if not ataxia.afflictions.aeon then
		send("outr "..num.." "..herb)
	end
end

-- THE COUNT OF WHAT WE CARRY has two sources for one OUTR: the game's item (gmcp.Char.Items.Add, 004) and the line
-- "You remove 1 plumbum, ..." (trigger clean-up/005). Either can come first, and each alone must be enough. So the
-- first of the two counts and leaves a note, and the second uses the note up. A note is good for 2 seconds.
-- ataxiaTemp.outriftNotes[herb] = { by = "item" | "line", n = amount not yet seen from the other source, at = time }
-- It ends when the other source has used it up, after 2 seconds, or with the count (INR ALL).
local NOTE_LIFE = 2
function ataxia_countOutrift(herb, amount, by)
  ataxiaTemp.outriftNotes = ataxiaTemp.outriftNotes or {}
  local notes, now = ataxiaTemp.outriftNotes, getEpoch()
  local note = notes[herb]
  if note and now - note.at > NOTE_LIFE then note = nil end
  if note and note.by ~= by then
    local both = math.min(note.n, amount)
    note.n, amount = note.n - both, amount - both
    if note.n <= 0 then note = nil end
  end
  if amount > 0 then
    note = { by = by, n = (note and note.n or 0) + amount, at = now }
    ataxiaTemp.outrifted[herb] = (ataxiaTemp.outrifted[herb] or 0) + amount
  end
  notes[herb] = note
end

--The line of the game (trigger clean-up/005).
function outrifted(herb, num)
	local what = returnHerbName(herb)
  local amount = tonumber(num)

  if what and amount then
    ataxia_countOutrift(what, amount, "line")
  end
end


function inrifted()
  ataxia_resetOutrifted()
	if ataxiaTemp.inraTimer then killTimer(ataxiaTemp.inraTimer) end
	ataxiaTemp.inraTimer = tempTimer(3, [[ataxiaTemp.inraTimer = nil; ataxia_precacheQueue()]])
end

function ataxia_resetOutrifted()
	ataxiaTemp.outriftNotes, ataxiaTemp.riftEmpty = {}, nil
	ataxiaTemp.outrifted = {
		antimony = 0,
		argentum = 0,
		arsenic = 0,
		ash = 0,
		aurum = 0,
		azurite = 0,
		bayberry = 0,
		bellwort = 0,
		bisemutum = 0,
		bloodroot = 0,
		calamine = 0,
		calcite = 0,
		cinnabar = 0,
		cohosh = 0,
		cuprum = 0,
		dolomite = 0,
		echinacea = 0,
		elm = 0,
		ferrum = 0,
		ginger = 0,
		ginseng = 0,
		goldenseal = 0,
		gypsum = 0,
		hawthorn = 0,
		irid = 0,
		kelp = 0,
		kola = 0,
		lobelia = 0,
		magnesium = 0,
		malachite = 0,
		myrrh = 0,
		pear = 0,
		plumbum = 0,
		potash = 0,
		quartz = 0,
		quicksilver = 0,
		realgar = 0,
		sileris = 0,
		skullcap = 0,
		stannum = 0,
		valerian = 0,
	}
end
