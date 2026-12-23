--[[mudlet
type: script
name: Adaptive Parry
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- System-related
- Self Limb Tracking
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-------------------------------------------------------------------
-- ADAPTIVE PARRY ("slc parry adaptive", the default): a mixed parry over the limbs of his kill
-------------------------------------------------------------------
-- A parry that follows his last hit, or that sits on one limb, is read by any opponent whose system watches for "parried".
-- This one draws our limb at random after each swing of his. The chances: a limb weighs more when his next swing is likely to
-- go there (his own answers to a parry and to a hit in this fight, over a prior from the logs) and when it is nearer a break;
-- then they are levelled so that no limb is a better choice for him than another. WHICH limbs: his class's row
-- (ataxiaThreat.row: the limbs his kill needs), and each other limb he has aimed at. An opponent who keeps hitting the limb we
-- parry gets a fixed parry there.
--
-- The same rule and the same numbers are policy "adaptive" in tools/parry_sim.py, with the simulation that chose them
-- (tools/test_parry_sim.py compares the numbers). PvE never comes here: mode "bashing" is its own function (003).
-- Docs: .claude/projects/defense/README.md, "The adaptive parry".

local LIMBS = {"head", "torso", "left arm", "right arm", "left leg", "right leg"}
local MIRROR = {["left arm"] = "right arm", ["right arm"] = "left arm", ["left leg"] = "right leg", ["right leg"] = "left leg"}
local LEGS = {"left leg", "right leg"}
local LAM, OFF_ROUTE, HOLD_AFTER, HOLD, STRENGTH, EPSILON = 0.7, 0.5, 2, 0.95, 4, 0.10
local PRIOR = {
	parried = {same = 0.42, mirror = 0.14, other = 0.44},
	hit = {same = 0.52, mirror = 0.18, other = 0.30},
}
local BLADE_GAP = 0.6  -- s: the blades of one swing arrive together; the same limb within this time is the same swing
local FIGHT_GAP = 60   -- s without a swing: the next one opens a new fight, and what we learned is dropped
local MAX_SWINGS = 40  -- the newest swings that we keep: his habit of now

local function now() return (getEpoch and getEpoch()) or os.time() end

local function mix()
	ataxiaTemp = ataxiaTemp or {}
	local m = ataxiaTemp.parryMix
	if not m or (m.at and now() - m.at > FIGHT_GAP) then
		m = {swings = {}, stale = true}
		ataxiaTemp.parryMix = m
	end
	return m
end

-- Does the route have a limb that is not broken? Then a draw from before (every limb was broken) is out of date.
local function anyWhole(chances)
	for l in pairs(chances or {}) do if not ataxia_selfLimbBroken(l) then return true end end
	return false
end

-- One blade of his at `limb`, landed ("hit") or stopped ("parried"). Called by ataxia_raiseLimbDamage and ataxia_parrySuccess.
-- The habits are one person's: a swing of another known name starts a new mix.
function ataxia_parrySwing(limb, out)
	local cfg = selfLimbDamage and selfLimbDamage.config
	if not cfg or cfg.parryMode ~= "adaptive" then return end
	local m, t = mix(), now()
	local who = classDetect and classDetect.state and classDetect.state.attackerName
	who = type(who) == "string" and who:lower() or nil
	if who and m.who ~= who then
		if #m.swings > 0 then
			m = {swings = {}}
			ataxiaTemp.parryMix = m
		end
		m.who = who
	end
	local last = m.swings[#m.swings]
	if last and last.limb == limb and m.at and t - m.at < BLADE_GAP then
		if out == "hit" then last.out = "hit" end
	else
		m.swings[#m.swings + 1] = {limb = limb, out = out}
		if #m.swings > MAX_SWINGS then table.remove(m.swings, 1) end
	end
	m.at, m.stale = t, true
end

-- The chance of each limb for his next swing.
local function nextSwing(swings, limbs)
	local p, last = {}, swings[#swings]
	if not last then
		for _, l in ipairs(limbs) do p[l] = 1 / #limbs end
		return p
	end
	local count, aimed, n = {same = 0, mirror = 0, other = 0}, {}, 0
	for i, s in ipairs(swings) do
		aimed[s.limb] = (aimed[s.limb] or 0) + 1
		local after = swings[i + 1]
		if after and s.out == last.out then
			n = n + 1
			local k = after.limb == s.limb and "same" or after.limb == MIRROR[s.limb] and "mirror" or "other"
			count[k] = count[k] + 1
		end
	end
	local q = {}
	for k, prior in pairs(PRIOR[last.out]) do q[k] = (count[k] + STRENGTH * prior) / (n + STRENGTH) end
	local mirror = MIRROR[last.limb]
	if not (mirror and table.contains(limbs, mirror)) then q.other = q.other + q.mirror end
	local seen, total = 0, 0
	for _, l in ipairs(limbs) do
		if l ~= last.limb and l ~= mirror then seen = seen + 1 + (aimed[l] or 0) end
	end
	for _, l in ipairs(limbs) do
		p[l] = l == last.limb and q.same or l == mirror and q.mirror or q.other * (1 + (aimed[l] or 0)) / seen
		total = total + p[l]
	end
	for l, v in pairs(p) do p[l] = v / total end
	return p
end

-- The chances that leave him no better limb: (1 - chance) x value is the same for each limb that we cover.
local function level(values)
	local items = {}
	for _, l in ipairs(LIMBS) do if values[l] then items[#items + 1] = l end end
	table.sort(items, function(a, b) return values[a] > values[b] end)
	local sum, c, best = 0, 0, 0
	for i, l in ipairs(items) do
		sum = sum + 1 / values[l]
		local cut = (i - 1) / sum
		if values[l] > cut then c, best = cut, i end
	end
	local out = {}
	for i, l in ipairs(items) do out[l] = i <= best and 1 - c / values[l] or 0 end
	return out
end

-- The chance of each limb for our next parry, and the reason in words. `route` = the limbs of his row, `swings` = his swings
-- so far, `current` = the limb we parry now. It reads the limb damage and changes nothing.
function ataxia_parryChances(route, swings, current)
	local limbs, onRoute = {}, {}
	for _, l in ipairs(route) do limbs[#limbs + 1] = l; onRoute[l] = true end
	for _, l in ipairs(LIMBS) do
		if not onRoute[l] then
			for _, s in ipairs(swings) do
				if s.limb == l then limbs[#limbs + 1] = l; break end
			end
		end
	end
	local live = {}
	for _, l in ipairs(limbs) do if not ataxia_selfLimbBroken(l) then live[#live + 1] = l end end
	if #live == 0 then live = limbs end

	-- A kill of two limbs with both one hit from a break: one held limb stops it, a draw does not.
	if #route == 2 then
		local prepped, hold = true, nil
		for _, l in ipairs(route) do
			if table.contains(live, l) then
				prepped = prepped and ataxia_selfHitsToBreak(l) <= 1
				hold = (l == current or not hold) and l or hold
			end
		end
		if hold and prepped then return {[hold] = 1}, "both limbs of his kill are one hit from a break: hold one" end
	end

	local p, values = nextSwing(swings, limbs), {}
	for _, l in ipairs(live) do
		values[l] = (onRoute[l] and 1 or OFF_ROUTE) * (LAM * p[l] * #limbs + 1 - LAM) / math.max(1, ataxia_selfHitsToBreak(l) - 1)
	end
	local out = level(values)
	for l, v in pairs(out) do out[l] = (1 - EPSILON) * v + EPSILON / #live end

	local last = swings[#swings]
	local run = last and #swings >= HOLD_AFTER and out[last.limb] ~= nil
	for i = #swings - HOLD_AFTER + 1, #swings do
		run = run and swings[i].limb == last.limb and swings[i].out == "parried"
	end
	if run then
		for l, v in pairs(out) do out[l] = (1 - HOLD) * v + (l == last.limb and HOLD or 0) end
		return out, "he keeps hitting " .. last.limb .. " into our parry: stay there"
	end
	return out, "mixed by his next swing and the nearest break"
end

-- Called at each prompt (ataxia_parryCheck). It draws again only after a new swing, a break of the drawn limb, or, before his first
-- swing, a new class. Once he swings, the row is the one of the last draw until his next swing: the class we face can change between
-- two prompts (a target change, a spec line), and a draw without a swing shows him our move. A row with a known kill is not given
-- up for one without.
function ataxia_adaptiveParry()
	local m = mix()
	local st = classDetect and classDetect.state
	local class = ataxia_facingClass and ataxia_facingClass()
	local row, key
	if ataxiaThreat and ataxiaThreat.row then
		row, key = ataxiaThreat.row(class, st and st.attackerClass == class and st.attackerSpec or nil)
	end
	if m.row and (#m.swings > 0 and not m.stale or m.row.known and not (row and row.known)) then row, key = m.row, m.key end
	local broken = m.drawn and ataxia_selfLimbBroken(m.drawn) and true or false
	if m.stale or not m.drawn or m.key ~= key or (broken and (not m.broken or anyWhole(m.chances))) then
		local chances, why = ataxia_parryChances(row and row.parry or LEGS, m.swings, ataxia.parrying.limb)
		local roll, sum, pick = math.random(), 0, nil
		for _, l in ipairs(LIMBS) do
			if chances[l] then
				sum = sum + chances[l]
				if not pick or roll >= sum - chances[l] then pick = l end
			end
		end
		m.drawn, m.row, m.key, m.stale, m.chances = pick, row, key, nil, chances
		m.broken = ataxia_selfLimbBroken(pick) and true or false
		m.why = string.format("%s: %s", not row and "class not known, the legs" or row.known and key .. ", the limbs of his kill"
			or key .. ", no kill limb on file, the legs", why)
		if ataxia_decision and pick ~= ataxia.parrying.limb then ataxia_decision("parry", pick, m.why) end
	end
	ataxia.parrying.shouldparry = m.drawn
end

-- The line of `slc`: the limb, the chances and the reason.
function ataxia_adaptiveParryText()
	local m = ataxiaTemp and ataxiaTemp.parryMix
	if not (m and m.drawn and m.chances) then return "no swing and no prompt yet" end
	local t = {}
	for _, l in ipairs(LIMBS) do
		if m.chances[l] then t[#t + 1] = string.format("%s %d%%", l, math.floor(100 * m.chances[l] + 0.5)) end
	end
	return string.format("%s now (%s). %s", m.drawn, table.concat(t, ", "), m.why)
end

-- ONE-SHOT: "stand" was the default until this rule came, so a config without the mark gets "adaptive" in its place. Called on the
-- live config at load, and on a saved or backed-up config BEFORE it is merged (001_Save_Load_Settings).
function ataxia_parryMigrate(cfg)
	if type(cfg) ~= "table" or cfg.parryAdaptive then return end
	cfg.parryAdaptive = true
	if cfg.parryMode == "stand" then cfg.parryMode = "adaptive" end
	if cfg.parryModeSaved == "stand" then cfg.parryModeSaved = "adaptive" end
end
ataxia_parryMigrate(selfLimbDamage and selfLimbDamage.config)
