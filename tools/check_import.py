#!/usr/bin/env python3
"""An import of the package into a running session leaves the session as it was: every script loads, no handler and no temporary
trigger, alias or key is there twice, and what the player typed is still set. The same settings are there after a restart of Mudlet.

    python -B tools/check_import.py       # CI

Why (v4.7.807). The maintainer imports each release into a running Mudlet. That runs every script again over a logged-in session, and no
other gate does this. Found by hand on the tree of v4.7.806: two event handlers that ran once more after each import, and 23 class
options that a player had typed and the scripts set back to their default without a word.

How. The world of tools/check_bodies.py (the whole package, a made character logged in). Then what Mudlet does at an import:
sysUninstallPackage, every script in the order of the package, sysInstallPackage. Before it, each row of PATHS in
misc_scripts/057_Kept_Settings.lua gets another value through ataxia_keepSetting. A second new world gets only the saved values, and the
event of a login.

It cannot see an option that neither PATHS nor OWN_STORE names (a new option that a command sets needs its row), a timer that starts itself
again, a window that is there twice, or what another class than CLASS makes at its login.

Exit status: 0 = clean, 1 = an error, a thing that is there twice or a setting that is lost, 2 = NOT RUN (no lupa, no yaml, no rows).
"""
import os
import re
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
KEPT = os.path.join(os.path.dirname(HERE), "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "misc_scripts", "057_Kept_Settings.lua")
PACKAGE = "Book_of_Leviticus"
CLASS = "Runewarden"
# Options with a file of their own, which only a login reads: the script may not set them again at an import.
OWN_STORE = ["ldm.enabled", "classDetect.state.enabled"]

LUA = r"""
function import_holder(path)
  local t, key = _G, nil
  for part in path:gmatch("[^.]+") do
    if key then t = t[key] end
    if type(t) ~= "table" then return nil end
    key = part
  end
  return t, key
end
function import_read(path)
  local t, key = import_holder(path)
  return t and tostring(t[key]) or "no table"
end
-- Another value than the default, of the same type, as a command does it. nil and why, or the new value as text.
function import_type(path)
  local t, key = import_holder(path)
  if not t then return nil, "no table holds it" end
  local v = t[key]
  if type(v) == "boolean" then v = not v elseif type(v) == "number" then v = v + 1 elseif type(v) == "string" then v = v .. "x" else v = 5 end
  t[key] = v
  local ok, why = ataxia_keepSetting(path)
  if not ok then return nil, tostring(why) end
  return tostring(v)
end
function import_counts()
  local n = {}
  local function add(what) n[what] = (n[what] or 0) + 1 end
  for _, h in pairs(bodies_handlers) do add("handler of " .. h.event .. " from " .. h.from) end
  for _, x in ipairs(bodies_temps) do if x.code ~= nil then add("temporary " .. x.kind .. " " .. tostring(x.pattern)) end end
  for _, x in pairs(bodies_made) do add("temporary " .. x) end
  return n
end
function import_flip(path) local t, key = import_holder(path) t[key] = not t[key] return tostring(t[key]) end
function import_default(path) local d = ataxiaTemp.keptDefaults[path] return d and tostring(d.v) or "not noted" end
function import_kept() local c = {}; for k, v in pairs(ataxia.settings.kept) do c[#c + 1] = { k, v } end return c end
"""


def paths(text=None):
    if text is None:
        with open(KEPT, encoding="utf-8") as handle:
            text = handle.read()
    return re.findall(r'^\s*\{"([\w.]+)", "[^"]+"(?:, [^}]+)?\},', text, re.M)


def again(lua, scripts):
    """Run the import. [(script, error)]."""
    load = lua.eval("function(code, name) local f, e = loadstring(code, '=' .. name); if not f then return e end "
                    "local ok, why = pcall(f); if not ok then return tostring(why) end end")
    raise_event, errors = lua.globals().raiseEvent, []
    raise_event("sysUninstallPackage", PACKAGE)
    for name, code, _ in scripts:
        err = load(code, name)
        if err:
            errors.append((name, err))
    raise_event("sysInstallPackage", PACKAGE)
    return errors


def grown(before, after):
    """[(what, before, after)] of what is there more often than before."""
    return sorted((k, before.get(k, 0), n) for k, n in after.items() if n > before.get(k, 0))


def check(rows, scripts=None, cls=CLASS):
    """The list of the faults."""
    import check_bodies as cb
    import check_load as cl
    scripts = list(cl.scripts()) if scripts is None else scripts
    lua, bad = cb.world(cls, "pvp", scripts)
    faults = ["%s: %s" % (name, err[0]) for name, err in bad.items()]
    lua.execute(LUA)
    g = lua.globals()
    typed, first = {}, {}
    own = {path: g.import_flip(path) for path in OWN_STORE}
    for path in rows:
        first[path] = g.import_read(path)
        value = g.import_type(path)
        if isinstance(value, tuple):
            faults.append("%s is not kept: %s" % (path, value[1]))
        else:
            typed[path] = value
    before = dict(g.import_counts())
    for name, err in again(lua, scripts):
        faults.append("an import raises in %s: %s" % (name, err))
    for what, a, b in grown(before, dict(g.import_counts())):
        faults.append("an import adds a second %s (%d, then %d)" % (what, a, b))
    for path, value in typed.items():
        if g.import_read(path) != value:
            faults.append("%s: typed %s, after an import %s" % (path, value, g.import_read(path)))
        # The default must be what the script sets, never what the player typed. (Not set at all is off.)
        default = g.import_default(path)
        if default not in ("not noted", first[path]) and {default, first[path]} != {"nil", "false"}:
            faults.append("%s: the script sets %s, and after an import %s counts as the default" % (path, first[path], default))
    for path, value in own.items():
        if g.import_read(path) != value:
            faults.append("%s: typed %s, after an import %s" % (path, value, g.import_read(path)))
    kept = [(row[1], row[2]) for row in g.import_kept().values()]

    new, _ = cb.world(cls, "pvp", scripts)
    new.execute(LUA)
    g = new.globals()
    new.execute("ataxia.settings.kept = {}; ataxiaTemp.keptFresh = true")
    for path, value in kept:
        g.ataxia.settings.kept[path] = value
    g.raiseEvent("ataxia system loaded")
    for path, value in typed.items():
        if g.import_read(path) != value:
            faults.append("%s: typed %s, after a restart %s" % (path, value, g.import_read(path)))
    return faults


def main():
    try:
        import lupa.lua51  # noqa: F401
        import yaml  # noqa: F401
    except ImportError as err:
        print("NOT RUN: %s" % err)
        return 2
    rows = paths()
    if not rows:
        print("NOT RUN: no rows in PATHS of %s" % KEPT)
        return 2
    faults = check(rows)
    for fault in faults:
        print("FAIL  " + fault)
    print("%s: an import into a running session, %d kept settings, %d faults" % ("FAIL" if faults else "OK", len(rows), len(faults)))
    return 1 if faults else 0


if __name__ == "__main__":
    sys.exit(main())
