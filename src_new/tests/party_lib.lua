-- party_lib.lua -- the REAL one-line party call (ataxia_partyAffs, the end of ataxia/016) for a test that runs a trigger body: it sends at
-- once, because no timer runs in such a test. mock_mudlet loads it; a test that loads 016 itself loads this again after it. A test with a
-- private world gives it its own send: test_partyAffsWith(sendFn). Gathering one hit's calls is tested in test_party_one_line.lua.
local fh = io.open("src_new/scripts/levi_ataxia/levi/ataxia/016_Targeting_Functions.lua", "r")
if not fh then return end -- tools/test_ci_local.py runs the mock in a tree without the package
local src = fh:read("*a"):gsub("\r\n", "\n"); fh:close()
local block = assert(src:match("\n(local PARTY_GATHER = .*)$"), "party_lib: ataxia/016 has no PARTY_GATHER block")
assert((loadstring or load)(block))()
local real = ataxia_partyAffs
function test_partyAffsWith(sendFn)
  return function(who, words)
    local keepSend, keepTimer = send, tempTimer
    send, tempTimer = sendFn or keepSend, nil
    local ok, res = pcall(real, who, words)
    send, tempTimer = keepSend, keepTimer
    if not ok then error(res, 0) end
    return res
  end
end
ataxia_partyAffs = test_partyAffsWith(nil)
