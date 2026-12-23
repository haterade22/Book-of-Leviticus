-- v4.7.681: the package never resets the game's timeout. tools/check_orphans.py refuses the GMCP message in
-- shipped code; this file tests the clean-up of a client that was open during the reimport.
local PATH = "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/030_GMCP_Consumers.lua"

-- Loads the real 030 with an old client's globals; gives back the killed timer ids and what is left of both globals.
local function load030(fn, timer)
  local names = { "keepAlive", "keepAliveTimer", "killTimer", "gmcp", "sendGMCP", "ataxia", "ataxiaGmcpConsumers",
                  "registerAnonymousEventHandler", "killAnonymousEventHandler" }
  for k in pairs(_G) do
    if type(k) == "string" and k:find("^ataxiaGmcpConsumers_") then names[#names + 1] = k end
  end
  local saved, killed = {}, {}
  for _, n in ipairs(names) do saved[n] = rawget(_G, n) end
  local had = {}
  for k in pairs(_G) do had[k] = true end
  keepAlive, keepAliveTimer, gmcp, ataxia, ataxiaGmcpConsumers = fn, timer, nil, {}, {}
  killTimer = function(id) killed[#killed + 1] = id; return true end
  registerAnonymousEventHandler = function() return 1 end
  killAnonymousEventHandler = function() return true end
  local ok, err = pcall(dofile, PATH)
  local left = { keepAlive, keepAliveTimer }
  for k in pairs(_G) do if not had[k] then _G[k] = nil end end
  for _, n in ipairs(names) do _G[n] = saved[n] end
  if not ok then error(err, 0) end
  return killed, left
end

describe("no keep-alive", function()
  it("stops the timer that an older version left in an open client", function()
    local killed, left = load030(function() end, 3434)
    expect(#killed).toBe(1)
    expect(killed[1]).toBe(3434)
    expect(next(left)).toBe(nil)
  end)

  it("kills nothing when no old timer is there", function()
    local other = function() end
    local killed, left = load030(other, nil)
    expect(#killed).toBe(0)
    expect(left[1]).toBe(other) -- another package's function
  end)
end)
