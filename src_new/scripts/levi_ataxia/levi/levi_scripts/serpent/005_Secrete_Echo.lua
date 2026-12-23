--[[mudlet
type: script
name: Serpent Secrete Echo
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- Serpent
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- Our "You secrete <venom> and deftly bring <weapon> to your mouth, letting the venom drip upon it." lines
-- (a DSTAB prints two in a row, a flay one) are replaced by ONE line that names the afflictions
-- (the maintainer, 2026-12-17: "ECHO the secrete to the Affliction and just replace the line").
--   (LEVI): [serpent] Secreting Paralysis + Clumsiness
-- The first secrete of a round is replaced IN PLACE (so the line keeps its place among the game lines).
-- A second secrete one or two rows later is deleted and the first line is rewritten with both afflictions.
-- Called by triggers/serpent/025_Secrete_Replace. The readers of the line (633_Weapon_Envenomed) still
-- fire: Mudlet matches every trigger against the original line text, whatever one of them does to the buffer
-- (UNVERIFIED live: docs/live-checks.md).
serpent = serpent or {}
serpent.secrete = serpent.secrete or { affs = {}, row = nil, at = 0 }

-- A venom with no affliction of its own prints its venom name (camus, sumac, loki).
local NO_AFF = { camus = true, sumac = true, loki = true, epseth = true, epteth = true }

function serpent_secreteAffName(venom)
  venom = tostring(venom or ""):lower()
  if venom == "" then return "?" end
  local aff
  if not NO_AFF[venom] then
    aff = serpent.VENOM_TO_AFF and serpent.VENOM_TO_AFF[venom]
    if not aff and type(venom_to_aff) == "function" then aff = venom_to_aff(venom) end
  end
  if type(aff) ~= "string" or aff == "" or aff == "random" then aff = venom end
  return (aff:gsub("^%l", string.upper))
end

local function text(affs)
  local S = ataxiagui and ataxiagui.style
  local T = S and S.TEXT or { body = "NavajoWhite", value = "white" }
  local parts = {}
  for i, a in ipairs(affs) do parts[i] = "<" .. T.value .. ">" .. a .. "<" .. T.body .. ">" end
  local prefix = S and S.prefix and S.prefix("serpent") or "(LEVI): [serpent] "
  return prefix .. "<" .. T.body .. ">Secreting " .. table.concat(parts, " + ") .. "<reset>"
end

-- Call it from the trigger of the secrete line. Returns true and "replaced" or "merged".
function serpent_secreteLine(venom)
  local st = serpent.secrete
  local aff = serpent_secreteAffName(venom)
  local row = getLineNumber()
  local now = getEpoch and getEpoch() or 0
  if st.row and row - st.row >= 1 and row - st.row <= 2 and now - st.at < 1 then
    -- The same round: this line goes, the first echo says both.
    st.affs[#st.affs + 1] = aff
    st.at = now
    deleteLine()
    moveCursor(0, st.row)
    selectCurrentLine()
    creplace(text(st.affs))
    moveCursorEnd()
    return true, "merged"
  end
  st.affs, st.row, st.at = { aff }, row, now
  selectCurrentLine()
  creplace(text(st.affs))
  return true, "replaced"
end
