-- test_pronoun_slots.lua -- a trigger about another player fires for he, she AND fae.
--
-- The game has three genders: he/she/fae, his/her/faes, him/her/faen, himself/herself/faenself
-- (kb/raw/help/3.6_emoting-and-the-emote-command.txt, lines 74-78). A pattern that listed he|she only never
-- fired on a fae player, and failed silently. These run each trigger's REAL patterns (trigger_lib) against one
-- line per gender. Source of the forms: the HELP table above (SOURCE). The lines with the fae forms are
-- UNCAPTURED: they are the captured he/she lines with the pronoun swapped by that table. The maintainer asked
-- for "they" as well (2026-12-17); the game sends no "they" (UNCAPTURED), so it is not matched.
-- The gate that keeps a new gendered-only slot out: tools/check_pronouns.py.

local TL = dofile("src_new/tests/trigger_lib.lua")
local TD = "src_new/triggers/levi_ataxia/for_levi/leviticus/"

local function fires(file, line)
  return TL.anyMatches(TL.patterns(TD .. file), line)
end

local function allThree(file, template, forms)
  for gender, form in pairs(forms) do
    local line = template:gsub("%$(%a+)", function(k) return form[k] end)
    it(file .. " fires for " .. gender, function()
      expect(fires(file, line)).toBeTrue()
    end)
  end
end

local HE   = { subj = "he",  poss = "his",  obj = "him",  refl = "himself" }
local SHE  = { subj = "she", poss = "her",  obj = "her",  refl = "herself" }
local FAE  = { subj = "fae", poss = "faes", obj = "faen", refl = "faenself" }  -- UNCAPTURED line shape
local ALL  = { he = HE, she = SHE, fae = FAE }

describe("a subject pronoun slot (122 NO SHIELD: he|she|fae)", function()
  allThree("122_NO_SHIELD.lua",
    "You launch a magma-wreathed fist at Xarthus, but $subj ducks aside at the last moment.", ALL)
end)

describe("a possessive slot (118 JUGGERNAUT COMPLETE: his|her|faes)", function()
  allThree("118_JUGGERNAUT_COMPLETE.lua",
    "You charge into Xarthus, $poss feeble form crumpling under your terrible assault.", ALL)
end)

describe("a reflexive slot (637 Target Left: himself|herself|faenself)", function()
  allThree("637_Target_Left.lua", "Xarthus launches $refl to the east in a great leap.", ALL)
end)

describe("three slots in one line (770 Battlecry Stun: possessive twice, object once)", function()
  allThree("770_Battlecry_Stun.lua",
    "Xarthus falls to $poss knees and clutches $poss ears as the shaft of sound strikes $obj.", ALL)
end)

describe("the compact forms s?he and h(?:is|er) (656 Judge II)", function()
  allThree("656_Judge_II.lua",
    "Xarthus swings the crackling mace about $poss head, gathering momentum as $subj bears down on you.", ALL)
end)

describe("a pattern that does not name a pronoun still rejects a wrong word", function()
  it("122 does not fire for a made-up pronoun", function()
    expect(fires("122_NO_SHIELD.lua",
      "You launch a magma-wreathed fist at Xarthus, but xe ducks aside at the last moment.")).toBeFalse()
  end)
end)

-- The Lua literal form: `tostring(line):match("^" .. person .. " twists %a+ body out of harm's way%.$")`.
describe("a Lua pattern with %a+ in the pronoun slot (594 HEW)", function()
  local src = assert(io.open(TD .. "594_HEW.lua")):read("*a")
  local pat = src:match('match%("%^" %.%. person %.%. "( twists [^"]-)"%)')
  it("the source carries the %a+ literal", function()
    expect(pat ~= nil).toBeTrue()
    expect(pat:find("%a+", 1, true) ~= nil).toBeTrue()
  end)
  for gender, form in pairs(ALL) do
    it("matches " .. gender, function()
      expect(("Xarthus twists " .. form.poss .. " body out of harm's way."):match("^Xarthus" .. pat) ~= nil).toBeTrue()
    end)
  end
end)
