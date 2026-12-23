-- test_prioaff_door_2026_12_16.lua -- every `curing prioaff <aff>` goes through ataxia_prioAff (audit 2026-12-16, finding 6)
--
-- A bare send of `curing prioaff` does not give way to paralysis and leaves the slot record (ataxiaTemp.prioSlot) out of
-- date. The one door is ataxia_prioAff (algedonic_defense_1.0/001). A direct send is allowed only (a) inside the door
-- (`prioSend`), (b) as the fallback `else send(...)` of a line that calls the door first, (c) `prioaff none` (a release),
-- (d) the parser of the lag file (reads, does not send).

local ROOT = "src_new/scripts/levi_ataxia/levi"
local FILES = {
  "ataxia/004_Aff_gains_losses.lua",
  "ataxia/curing/004_Confusion_Disrupted.lua",
  "ataxia/can(x)/003_Lock_breakers.lua",
  "levi_scripts/dwb_runie/001_DWB_Runie_Logic.lua",
  "levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua",
}

describe("curing prioaff: no bare send outside the door", function()
  for _, f in ipairs(FILES) do
    it(f, function()
      local fh = assert(io.open(ROOT .. "/" .. f, "rb"))
      local text = fh:read("*a"); fh:close()
      local bare = {}
      local n, prev = 0, ""
      for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        n = n + 1
        local fallback = prev:find("ataxia_prioAff%w*%(") ~= nil -- (b): the line before calls the door
        prev = line
        local code = line:gsub("%-%-.*$", "")
        if code:find('send%("curing prioaff ') and not code:find("ataxia_prioAff%w*%(")
           and not code:find("prioaff none", 1, true) and not code:find("local function prioSend", 1, true) and not fallback then
          -- the door's own send is inside `prioSend`; allow it by file
          if f ~= "levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua" then bare[#bare + 1] = n .. ": " .. line end
        end
      end
      expect(table.concat(bare, " | ")).toBe("")
    end)
  end
end)
