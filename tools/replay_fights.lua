-- The clock, the timers and the events of tools/replay_fights.py, on top of the world of tools/check_bodies.lua.
local now, timers, last = 1000000, {}, 0
math.randomseed(1) -- the parry draws its limb: the same draw in each run, so that two versions can be compared
local found = {}
replay_sent = {}
getEpoch = function() return now end
tempTimer = function(d, f, again)
  last = last + 1
  timers[last] = { at = now + (tonumber(d) or 0), every = again == true and tonumber(d) or nil, f = f }
  return last
end
permTimer = function() last = last + 1; return last end
killTimer = function(i) local had = timers[i] ~= nil; timers[i] = nil; return had end
remainingTime = function(i) return timers[i] and timers[i].at - now or -1 end

local function try(what, f, ...)
  local args = { ... }
  local ok, why = xpcall(function() return f(unpack(args)) end, function(e) return tostring(e) end)
  if not ok then found[#found + 1] = what .. why end
end

raiseEvent = function(event, ...)
  for _, f in ipairs(handlers[event] or {}) do
    if type(f) == "string" then local g = _G; for p in f:gmatch("[^%.]+") do g = type(g) == "table" and g[p] or nil end; f = g end
    if type(f) == "function" then try("in a handler of " .. event .. ": ", f, event, ...) end
  end
end
send = function(c)
  c = tostring(c)
  replay_sent[#replay_sent + 1] = c
  if (" " .. c:lower() .. " "):find("[^%w]nil[^%w]") or c:find("table: ", 1, true) then found[#found + 1] = "it sends " .. c end
  raiseEvent("sysDataSendRequest", c)
  return true
end
sendAll = function(...) for _, c in ipairs({ ... }) do if type(c) == "string" then send(c) end end end

--- The errors since the last call, joined; nil when there is none.
function replay_errors() if #found > 0 then local all = table.concat(found, "\1"); found = {}; return all end end

--- Runs every timer that is due before `t`, each at its own time.
function replay_until(t)
  for _ = 1, 400 do
    local first
    for i, x in pairs(timers) do if x.at <= t and (not first or x.at < timers[first].at or (x.at == timers[first].at and i < first)) then first = i end end
    if not first then break end
    local x = timers[first]
    timers[first] = x.every and x.every > 0 and { at = x.at + x.every, every = x.every, f = x.f } or nil
    now = math.max(now, x.at)
    local f, why = x.f, nil
    if type(f) == "string" then f, why = loadstring(f, "=timer: " .. f:sub(1, 50)) end
    if type(f) == "function" then try("in a timer: ", f) elseif why then found[#found + 1] = "in a timer: " .. why end
  end
  now = math.max(now, t)
end

local compiled = {}
function replay_fire(code, name, m, text, mm)
  if not compiled[code] then compiled[code] = assert(loadstring(code, "=" .. name)) end
  matches, line, multimatches = m, text, mm or { m }
  try("", compiled[code])
end

function replay_target(name)
  ataxiaBasher.enabled, expandAlias = false, function() end
  matches = { "t " .. name, name }
  try("switchTarget: ", switchTarget, name)
  target = name
  if lb and lb.initTarget then lb.initTarget(name) end
end

function replay_list(what, add, name) -- what: Afflictions or Defences
  gmcp.Char[what] = gmcp.Char[what] or {}
  gmcp.Char[what][add and "Add" or "Remove"] = add and { name = name, cure = "", desc = "" } or { name }
  bodies_gmcp("gmcp.Char." .. what .. (add and ".Add" or ".Remove"))
end

-- The log has no numbers for a prompt, so they are made: they move, and the balances come and go.
function replay_prompt(i)
  local v = gmcp.Char.Vitals
  v.hp, v.mp = tostring(3000 + (i * 37) % 3000), tostring(2500 + (i * 53) % 2500)
  v.bal, v.eq = i % 3 == 0 and "0" or "1", i % 4 == 0 and "0" or "1"
  bodies_gmcp("gmcp.Char.Vitals")
end

--- The callback of a temporary trigger: a function, or Lua code as text.
function replay_call(f, m, text)
  matches, line, multimatches = m, text, { m }
  if type(f) == "string" then
    local code, why = loadstring(f, "=" .. f:sub(1, 50))
    if not code then found[#found + 1] = tostring(why) return end
    f = code
  end
  try("", f)
end
