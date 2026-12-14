#!/usr/bin/env python3
"""Dawnwatch in a mock client under real Lua 5.1, several guildmates at once.

Usage (from the workspace root):
    tools\\.venv\\Scripts\\python.exe -I tests\\dawnwatch\\run.py [--only <text>] [--quiet] [--addon <folder>]

Each scenario gets a world of its own (mock.lua) : it creates the guildmates it needs, each of whom runs the
addon as the game loads it (every Lua file the TOC lists, in its order) with saved data and frames of their
own, and the guild channel carries their messages between them.
The mock rejects any widget method and any event name that the client's own API documentation
(refs\\wow-ui-source) does not list, so a call this client does not have fails here and not in the game.
A simulation : it shows what the addon does with the answers the mock gives, not what the game answers.
"""
import os
import re
import sys

from lupa import lua51

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
NAME = "Dawnwatch"
ADDON = os.path.join(ROOT, "addons", NAME)


def find_refs():
    """refs\\wow-ui-source of this workspace, or of the one this copy lies inside."""
    folder = ROOT
    for _ in range(6):
        candidate = os.path.join(folder, "refs", "wow-ui-source", "Interface", "AddOns")
        if os.path.isdir(candidate):
            return candidate
        folder = os.path.dirname(folder)
    return os.path.join(ROOT, "refs", "wow-ui-source", "Interface", "AddOns")


UI_SOURCE = find_refs()
DOCS = os.path.join(UI_SOURCE, "Blizzard_APIDocumentationGenerated")

GLUE = r"""
local mockSource, files, scenarioSource, pick, _, knownSource, eventsSource, extensions = ...
local known = assert(loadstring(knownSource, "=known"))()
local events = assert(loadstring(eventsSource, "=events"))()
local sim = assert(loadstring(mockSource, "@mock.lua"))(known, events)
sim.files = files
for at = 1, #extensions, 2 do assert(loadstring(extensions[at + 1], "@" .. extensions[at]))(sim) end
math.randomseed(20261120)
local scenarios = assert(loadstring(scenarioSource, "@scenarios.lua"))()
if pick == 0 then
	local names = {}
	for i, item in ipairs(scenarios) do names[i] = item.name end
	return table.concat(names, "\n")
end
local results = {}
local function flat(value)
	return (tostring(value):gsub("\r", "<cr>"):gsub("\n", " / "):gsub("\t", " "))
end
local function check(ok, label, detail)
	results[#results + 1] = (ok and "ok" or "FAILED") .. "\t" .. flat(label) .. "\t" .. (ok and "" or flat(detail == nil and "" or detail))
end
local ran, why = xpcall(function() scenarios[pick].fn(sim, check) end, function(problem) return debug.traceback(tostring(problem), 2) end)
check(ran, "the scenario ran to its end", why)
local problems = {}
for _, client in ipairs(sim.clients) do
	for _, problem in ipairs(client.errors) do problems[#problems + 1] = client.name .. ": " .. problem end
end
check(#problems == 0, "no Lua error in any client", table.concat(problems, " | "))
check(#sim.errors == 0, "no widget was asked for something this client does not document", table.concat(sim.errors, " | "))
return table.concat(results, "\n")
"""


def read(path):
    with open(path, encoding="utf-8") as handle:
        return handle.read()


DATA_NAME = "Dawnwatch_Data"
DATA_ADDON = os.path.join(ROOT, "addons", DATA_NAME)


def toc_files(addon):
    """The Lua files the TOC lists, in its order: name, source, name, source, ...
    Then the load-on-demand addon Dawnwatch_Data's files (0.31.0), named "Dawnwatch_Data\\<file>" : the mock does not
    load them with the addon, only when the addon asks C_AddOns.LoadAddOn for them. They come from the workspace's
    folder whatever --addon says (breaks.py copies only Dawnwatch)."""
    out = []
    for line in read(os.path.join(addon, NAME + ".toc")).splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            path = os.path.join(addon, *line.split("\\"))
            if not os.path.isfile(path) and "--allow-missing" in sys.argv:
                continue  # while the addon is being written : files the TOC names that are not there yet
            out += [line, read(path)]
    data_toc = os.path.join(DATA_ADDON, DATA_NAME + ".toc")
    if os.path.isfile(data_toc):
        for line in read(data_toc).splitlines():
            line = line.strip()
            if line and not line.startswith("#"):
                out += [DATA_NAME + "\\" + line, read(os.path.join(DATA_ADDON, *line.split("\\")))]
    return out


def scenario_source():
    """scenarios.lua, with every scenarios_*.lua joined to it : one chunk, so the later files use the first one's helpers."""
    first = read(os.path.join(HERE, "scenarios.lua")).rstrip()
    ending = "return scenarios"
    assert first.endswith(ending), "scenarios.lua must end with: return scenarios"
    parts = [first[:-len(ending)]]
    for name in sorted(os.listdir(HERE)):
        if name.startswith("scenarios_") and name.endswith(".lua"):
            parts.append("do\n" + read(os.path.join(HERE, name)) + "\nend\n")
    return "\n".join(parts) + "\n" + ending + "\n"


def mock_extensions():
    """mock_*.lua beside mock.lua : name, source, name, source, ..."""
    out = []
    for name in sorted(os.listdir(HERE)):
        if name.startswith("mock_") and name.endswith(".lua"):
            out += [name, read(os.path.join(HERE, name))]
    return out


def lua_set(names):
    return "{ " + ", ".join('["%s"] = true' % name for name in sorted(names)) + " }"


def known_methods():
    """Which methods each kind of widget has, according to the client's own documentation."""
    if not os.path.isdir(DOCS):
        return None

    def doc(name):
        return set(re.findall(r'Name = "(\w+)",\s*Type = "Function"', read(os.path.join(DOCS, name + "Documentation.lua"))))

    # The tooltip is only partly documented. What Blizzard's own UI code calls on it in this build counts too
    # (since 0.14.2 all of it, not only the shared part : SetHyperlink is called by its auction house).
    tooltip = set()
    for folder, _, files in os.walk(UI_SOURCE):
        for name in files:
            if name.endswith(".lua"):
                # a few of Blizzard's files are not UTF-8 : read as bytes, only the method names matter
                with open(os.path.join(folder, name), "rb") as handle:
                    tooltip |= set(re.findall(r"\bGameTooltip:(\w+)\(", handle.read().decode("latin-1")))

    base = doc("SimpleObjectAPI") | doc("SimpleFrameScriptObjectAPI")
    script_region = base | doc("SimpleScriptRegionAPI") | doc("SimpleScriptRegionResizingAPI") | doc("SimpleAnimatableObjectAPI")
    region = script_region | doc("SimpleRegionAPI")
    frame = script_region | doc("SimpleFrameAPI")
    # animation groups and their animations (0.21.0) : an object of their own, not a region
    animation = base | doc("SimpleAnimAPI")
    return {
        "Texture": region | doc("SimpleTextureBaseAPI") | doc("SimpleTextureAPI"),
        "FontString": region | doc("SimpleFontStringAPI"),
        "Frame": frame,
        "ScrollFrame": frame | doc("SimpleScrollFrameAPI"),
        "Button": frame | doc("SimpleButtonAPI"),
        "EditBox": frame | doc("SimpleEditBoxAPI"),
        "GameTooltip": frame | doc("FrameAPITooltip") | tooltip,
        "AnimationGroup": base | doc("SimpleAnimGroupAPI"),
        "Alpha": animation | doc("SimpleAnimAlphaAPI"),
        "Translation": animation | doc("SimpleAnimTranslationAPI"),
        "Rotation": animation | doc("SimpleAnimRotationAPI"),
        "Scale": animation | doc("SimpleAnimScaleAPI"),
        # model scenes and their actors (0.22.0, Santa's sleigh)
        "ModelScene": frame | doc("FrameAPIModelSceneFrame"),
        "ModelSceneActor": base | doc("FrameAPIModelSceneFrameActorBase") | doc("FrameAPIModelSceneFrameActor"),
        # dress-up models (0.25.0, the Gear page)
        "DressUpModel": frame | doc("SimpleModelAPI") | doc("FrameAPICharacterModelBase") | doc("FrameAPIDressUpModel"),
    }


def known_events():
    if not os.path.isdir(DOCS):
        return None
    events = set()
    for name in os.listdir(DOCS):
        if name.endswith(".lua"):
            events |= set(re.findall(r'LiteralName = "([A-Z0-9_]+)"', read(os.path.join(DOCS, name))))
    return events


def main():
    args = sys.argv[1:]
    quiet = "--quiet" in args
    only = args[args.index("--only") + 1].lower() if "--only" in args else None
    addon = args[args.index("--addon") + 1] if "--addon" in args else ADDON  # another copy of the addon, for trying a change
    mock, files, scenarios = read(os.path.join(HERE, "mock.lua")), toc_files(addon), scenario_source()
    methods, events = known_methods(), known_events()
    if not methods:
        print("note: refs\\wow-ui-source is missing, so widget methods and event names are not checked against the client.")
    known_source = "return nil"
    if methods:
        known_source = "return {\n" + "".join("  %s = %s,\n" % (kind, lua_set(names)) for kind, names in methods.items()) + "}"
    events_source = "return " + (lua_set(events) if events else "nil")

    def run(pick):
        lua = lua51.LuaRuntime(unpack_returned_tuples=True)
        return lua.execute("return function(...) " + "local run = assert(loadstring(select(5, ...), '@glue')) return run(...) end")(
            mock, lua.table_from(files), scenarios, pick, GLUE, known_source, events_source, lua.table_from(mock_extensions()))

    names = run(0).split("\n")
    total = failed = ran = 0
    for number, name in enumerate(names, start=1):
        if only and only not in name.lower():
            continue
        ran += 1
        lines = [line.split("\t") for line in run(number).split("\n") if line]
        bad = [line for line in lines if line[0] != "ok"]
        total += len(lines)
        failed += len(bad)
        if not quiet or bad:
            print(("ok     " if not bad else "FAILED ") + name + f"  ({len(lines)} checks)")
        for line in bad:
            print("    FAILED: " + line[1] + ("  -> " + line[2] if len(line) > 2 and line[2] else ""))
    print(f"\n{ran} scenarios, {total} checks, {failed} failed")
    return 1 if failed or not ran else 0


if __name__ == "__main__":
    sys.exit(main())
