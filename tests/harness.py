"""Loads the mod the way modDesc.xml lists it, on top of the simulated game."""
import io
import os
import re
import sys
import xml.etree.ElementTree as ET

from lupa import lua51 as lupa

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..")


def read(path):
    with io.open(path, encoding="utf-8-sig") as file:
        return file.read()


def get_texts(language="en"):
    root = ET.parse(os.path.join(ROOT, "l10n", "l10n_%s.xml" % language)).getroot()
    return {node.get("name"): node.get("text") for node in root.iter("text")}


def pair(text):
    values = [float(v.rstrip("px")) for v in (text or "100px 100px").split()]
    return values[0], values[-1]


def build_tree(lua, node):
    tree = lua.table()
    for name in ("id", "name", "profile", "onClick", "text"):
        if node.get(name) is not None:
            tree[name] = node.get(name)
    tree.x, tree.y = pair(node.get("position"))
    tree.width, tree.height = pair(node.get("size"))
    tree.children = lua.table(*[build_tree(lua, child) for child in node])
    return tree


SIDES = {
    "host": "",
    "dedicated": "g_dedicatedServer = {} g_localPlayer = nil",
    "client": "g_server = nil",
}


def new_game(side="host", setup="", is_started=True):
    """Returns a Lua runtime with the simulated game and all scripts of the mod."""
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(read(os.path.join(HERE, "game_stub.lua")))
    lua.execute(read(os.path.join(HERE, "gui_stub.lua")))
    lua.execute(SIDES[side])
    for name, text in get_texts().items():
        lua.globals().texts[name] = text
    for name in os.listdir(os.path.join(ROOT, "gui")):
        gui = ET.parse(os.path.join(ROOT, "gui", name)).getroot()
        lua.globals().guiTrees["mod/gui/" + name] = build_tree(lua, gui)

    mod_desc = ET.parse(os.path.join(ROOT, "modDesc.xml")).getroot()
    load = lua.eval("function(code, name) local f, e = loadstring(code, name) if f == nil then error(e) end f() end")
    specializations = mod_desc.findall("specializations/specialization")
    for node in mod_desc.findall("extraSourceFiles/sourceFile") + specializations:
        path = os.path.join(ROOT, node.get("filename"))
        load(read(path), "=" + os.path.basename(path))
    for node in specializations:
        lua.execute("table.insert(specClasses, %s) if %s.initSpecialization ~= nil then %s.initSpecialization() end"
                    % ((node.get("className"),) * 3))
    if setup:
        lua.execute(setup)
    if is_started:
        start(lua)
    return lua


def start(lua):
    """Loads the map and lets the player enter."""
    lua.execute('call("loadMap", "map") g_messageCenter:publish(MessageType.CURRENT_MISSION_LOADED)'
                ' g_messageCenter:publish(MessageType.OWN_PLAYER_ENTERED) frames(1)')


def send(source, event, source_connection, target, target_connection):
    """Carries an event from one game to another and runs it there."""
    name, values = source.globals().packEvent(event, source_connection)
    target.globals().unpackEvent(name, target.table(*[values[i] for i in range(1, len(values) + 1)]), target_connection)
    return name


def deliver(source, sent, source_connection, target, target_connection):
    """Carries all waiting events of a list and empties it."""
    names = []
    while len(sent) > 0:
        event = source.eval("table.remove")(sent, 1)
        names.append(send(source, event, source_connection, target, target_connection))
    return names


def read_xml(text):
    """Returns the values of an XML file the way the simulated game keeps them."""
    values = {}

    def convert(value):
        if value in ("true", "false"):
            return value == "true"
        try:
            return float(value)
        except ValueError:
            return value

    def visit(node, path):
        for name, value in node.attrib.items():
            values[path + "#" + name] = convert(value)
        if node.text and node.text.strip():
            values[path] = convert(node.text.strip())
        counts = {}
        for child in node:
            index = counts.get(child.tag, 0)
            counts[child.tag] = index + 1
            visit(child, "%s.%s%s" % (path, child.tag, "(%d)" % index if index > 0 else ""))

    root = ET.fromstring(text.encode("utf-8"))
    visit(root, root.tag)
    return values


def to_python(value):
    """Turns a Lua table into lists and dicts."""
    if lupa.lua_type(value) != "table":
        return None if lupa.lua_type(value) == "function" else value
    keys = list(value.keys())
    if keys and sorted(map(str, keys)) == sorted(map(str, range(1, len(keys) + 1))):
        return [to_python(value[k]) for k in range(1, len(keys) + 1)]
    return {str(k): to_python(value[k]) for k in keys}


def run_tests(tests):
    """tests: functions that raise an AssertionError when something is wrong, or tuples of a
    title and Lua code that returns true in a new game."""
    failed = 0
    for test in tests:
        title = test[0] if isinstance(test, tuple) else test.__doc__
        try:
            if isinstance(test, tuple):
                result = new_game(*test[2:]).execute(test[1])
                note = "" if result is True else " (%s)" % str(result)
            else:
                test()
                note = ""
        except (AssertionError, lupa.LuaError) as error:
            note = " (%s: %s)" % (type(error).__name__, str(error)[:700])
        failed += note != ""
        print(("ok    " if not note else "FAIL  ") + title + note)
    print("%d of %d passed" % (len(tests) - failed, len(tests)))
    return failed
