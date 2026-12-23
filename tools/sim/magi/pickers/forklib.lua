-- forklib.lua -- helpers the fork pickers share (tools/sim/magi/forks.json). A fork file does
--   local F = dofile("tools/sim/magi/pickers/forklib.lua")   (the simulator runs pickers from the repository root)
-- and returns function(S) -> command. S: see player_fire.lua, plus diss (dissonance stage), converged, vibes (name -> 1:
-- the room's vibrations), vclass (the victim's class row), blockers (aff -> 1: what blocks one of his class cures).
-- Every rule names its record; the order of the checks is the decision model (.claude/classes/magi.md "Adaptive forks").
local F = {}

function F.c(S, spell, x) return "cast " .. spell .. " at " .. S.T .. (x and (" " .. x) or "") end

-- The resonant spells and the two planes each grows (CHANNELS in magi_sim.py; .claude/classes/magi.md).
F.PAIRS = {
  magma = { "earth", "fire" }, bombard = { "air", "earth" }, mudslide = { "earth", "water" },
  dehydrate = { "fire", "water" }, fulminate = { "air", "fire" }, freeze = { "air", "water" },
}

-- The joint focus lock (.claude/classes/lock_types.md): with it the victim has only FOCUS, and fulminated turns that
-- into paralysis (kb/raw/live/affliction_show/fulminated.txt).
F.LOCK = { "paralysis", "asthma", "anorexia", "slickness" }
function F.missing(S)
  local out = {}
  for _, a in ipairs(F.LOCK) do if not S.affs[a] then out[#out + 1] = a end end
  return out
end

-- The lock holds what salves and herbs need: slickness (no salve), asthma (no smoking the slickness off), anorexia (no
-- eating it off, and maybe no sip). Then the finisher of a fork can stick.
function F.locked(S)
  local a = S.affs
  return a.slickness and a.asthma and a.anorexia
end

-- The health reading is our ASSESS after the last round (one round old).
function F.hp(S) return S.hpKnown and S.hp or nil end

-- A shield blocks every spell but METEORITE and ERODE (records 3273, 715); a converged target's does not (3149).
-- Erode MAINTAIN strips it now and keeps the resonance (715).
function F.shield(S)
  if S.shield and not S.converged then return F.c(S, "erode", "maintain") end
end

-- The kills, each on its record's condition; a fork names the ones it uses. nil when it is not ready.
-- With no health reading (no HEALTH INSPECTOR: ASSESS is removed, .claude/AGENTS.md:1629; no party call) DESTROY is
-- tried on a conflagrated target at most once in PROBE_S seconds: the game checks the 40% itself.
F.PROBE_S = 6
function F.killDestroy(S)
  if not S.conflagrated then return nil end
  local hp = F.hp(S)
  if hp then
    if hp <= 40 then return F.c(S, "destroy") end                                         -- 3257
    return nil
  end
  local m = S.mem
  if m and (not m.probeAt or S.now - m.probeAt >= F.PROBE_S) then
    m.probeAt = S.now
    return F.c(S, "destroy")
  end
end
function F.killTorso(S)
  if S.affs.serioustrauma and S.earth == 3 then return F.c(S, "emanation", "earth") end    -- 3148
end
function F.killGlaciate(S)
  local a, hp = S.affs, F.hp(S)
  if not a.frozen then return nil end                                                      -- 3147, 2044
  if S.water < 2 or S.air < 2 then return F.c(S, "freeze") end                              -- PLAYER: CONFLICTS #31
  if a.hypothermia or (hp and hp <= 60) then return F.c(S, "glaciate") end
  return F.c(S, "hypothermia")
end
function F.kill(S) return F.killDestroy(S) or F.killTorso(S) or F.killGlaciate(S) end

-- The spell that grows the two lowest planes (convergence needs every plane at 2: 3149).
function F.lowest(S)
  local best, bestv
  for spell, pl in pairs(F.PAIRS) do
    local v = math.min(S[pl[1]], 2) + math.min(S[pl[2]], 2)
    if bestv == nil or v < bestv or (v == bestv and spell < best) then best, bestv = spell, v end
  end
  return best
end

-- The class cure blockers we can give (victims.json blocked_by): weariness by DEHYDRATE (2050), prone by MUDSLIDE
-- (3144), stupidity by an OVERLOAD (3289). One a round, only while it is missing.
function F.blocker(S)
  local b, a = S.blockers or {}, S.affs
  if b.weariness and not a.weariness then return F.c(S, "dehydrate") end
  if b.prone and not a.prone and not a.paralysis then return F.c(S, "mudslide") end
  if b.stupidity and not a.stupidity and S.vibes and S.vibes.oscillate then
    return "vibe destabilise oscillate " .. S.T .. " stupidity"
  end
end

-- The leech lock (Tabethys's drill, kb/combat/fights/2026-12-16_tabethys_magi-vs-magi_win_Xd6XzKWI.md section 2):
-- magma, (fulminate,) dehydrate x2, mudslide, emanation water, freeze x2, emanation air, fulminate, mudslide, again.
-- Water cycles 0 -> 1 -> 2 (freezes or dehydrates) -> 3 (the mudslide: anorexia) -> 0 (emanation water: stuttering, a
-- freeze level, disrupted); air 0 -> 1 (fulminate: asthma) -> 2 (sensitivity) -> 3 (healthleech) -> 0 (emanation
-- air: paralysis, a stun, dizziness or asthma). Resonance: record 272; emanations 3148.
function F.leechLock(S)
  local a, m = S.affs, S.mem
  if not S.scalded and not a.slickness then return F.c(S, "magma") end
  if S.air == 3 then return F.c(S, "emanation", "air") end
  if S.water == 3 then return F.c(S, "emanation", "water") end
  if S.water == 2 then
    if S.air == 0 then return F.c(S, "fulminate") end            -- asthma just before the bonk (her order)
    if m then m.slid = true end
    return F.c(S, "mudslide")                                    -- slickness, prone; water 2 -> 3 anorexia
  end
  if not (m and m.slid) and not a.slickness then return F.c(S, "dehydrate") end   -- the opener's water
  if S.air == 0 then return F.c(S, "fulminate") end
  return F.c(S, "freeze")
end

-- The fire build to DESTROY (F1): burns are cured only by mending (a salve), one per salve balance (x1.5 while scalded);
-- a conflagration lasts while one burn does; conflagrate needs two burns (2217; fire 2 is a player's rule).
function F.fireBuild(S)
  local a = S.affs
  if not S.scalded then return F.c(S, "magma") end
  if not S.conflagrated and S.burns >= 2 and S.fire >= 2 then return F.c(S, "conflagrate") end   -- 2217
  if S.fire == 3 then return F.c(S, "emanation", "fire") end                                        -- two stacks (3148)
  if a.weariness and S.water < 3 then return F.c(S, "dehydrate") end                                -- weary: a burn (2050)
  if S.water < 2 then return F.c(S, "dehydrate") end
  if S.water == 2 and not a.slickness then return F.c(S, "mudslide") end                            -- no mending while slick
  return F.c(S, "firelash")
end

return F
