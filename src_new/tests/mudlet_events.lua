--- mudlet_events.lua -- Mudlet's own registration and dispatch of event handlers, for a test that needs its rules.
--- The rules of Mudlet 5.1.2 (mudlet-lua/lua/Other.lua, registerAnonymousEventHandler to dispatchEventToFunctions):
---   * a handler given by NAME is found again, and a second registration gives the same id;
---   * a ONE-SHOT is wrapped in a new closure, so it is never found again: each load of its script adds one more, and
---     each of them removes itself after its first run;
---   * a handler that raises goes to the global `showHandlerError(event, message)`, looked up at that moment.
--- mock_mudlet.lua has none of the three. Use: local E = dofile("src_new/tests/mudlet_events.lua").new()

local M = {}

function M.new()
  local E, handlers, byId, highest = {}, {}, {}, 0

  function E.kill(id)
    local found = byId[id]
    if not found then return nil end
    byId[id] = nil
    handlers[found.event][found.index] = nil
    return true
  end

  function E.register(event, func, isOneShot)
    local list = handlers[event]
    if type(func) == "string" then
      local text = string.format("return %s(...)", func)
      for index, handler in pairs(list or {}) do
        if debug.getinfo(handler, "S").source == text then
          for id, found in pairs(byId) do
            if found.event == event and found.index == index then return id end
          end
        end
      end
      func = assert(loadstring(text))
    end
    local newId
    if isOneShot then
      local inner = func
      func = function(...)
        if not inner(...) then E.kill(newId) end
      end
    end
    if not list then list = {}; handlers[event] = list end
    local index = #list + 1
    list[index] = func
    highest = highest + 1
    byId[highest] = { event = event, index = index }
    newId = highest
    return newId
  end

  function E.raise(event, ...)
    local list, run = handlers[event] or {}, {}
    for key, func in pairs(list) do run[#run + 1] = { key = key, func = func } end
    for _, h in ipairs(run) do
      if list[h.key] == h.func then
        local ok, err = pcall(h.func, event, ...)
        if not ok then showHandlerError(event, err) end
      end
    end
  end

  return E
end

return M
