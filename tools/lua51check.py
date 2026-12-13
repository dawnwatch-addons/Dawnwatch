"""Syntax-check WoW addon Lua with the reference Lua 5.1 parser (lupa's bundled lua51).

Files are compiled with loadstring() only; nothing is ever executed.

Usage:  python -I lua51check.py [--version] <file-or-dir> [...]
Exit:   0 = all files parse, 1 = syntax errors, 2 = usage, 3 = Lua 5.1 runtime unavailable
"""
import os
import sys

UTF8_BOM = b"\xef\xbb\xbf"


def load_checker():
    try:
        from lupa import lua51
    except ImportError as exc:
        print(f"lua51check: lupa.lua51 is not available ({exc}). Run: .\\wf.ps1 setup", file=sys.stderr)
        return None, None
    lua = lua51.LuaRuntime(encoding=None, register_eval=False, register_builtins=False)
    version = lua.eval("_VERSION")
    # "=L" keeps the chunk name short so Lua never truncates it; the real path is added on the Python side.
    check = lua.eval(
        "function(src) local f, err = loadstring(src, '=L') if f then return nil end return err end"
    )
    return check, version.decode("ascii", "replace")


def lua_files(target):
    if os.path.isfile(target):
        yield target
        return
    for folder, dirs, files in os.walk(target):
        dirs[:] = sorted(d for d in dirs if not d.startswith("."))
        for name in sorted(files):
            if name.lower().endswith(".lua"):
                yield os.path.join(folder, name)


def main(argv):
    args = [a for a in argv if a != "--version"]
    check, version = load_checker()
    if check is None:
        return 3
    if "--version" in argv:
        print(f"lua51check: parser reports {version}")
        if not args:
            return 0
    if not args:
        print(__doc__.strip(), file=sys.stderr)
        return 2

    checked = 0
    errors = 0
    for target in args:
        if not os.path.exists(target):
            print(f"ERROR {target}: no such file or directory")
            errors += 1
            continue
        base = target if os.path.isdir(target) else os.path.dirname(target)
        for path in lua_files(target):
            shown = os.path.relpath(path, base)
            checked += 1
            with open(path, "rb") as handle:
                source = handle.read()
            if source.startswith(UTF8_BOM):
                source = source[len(UTF8_BOM):]
            if source.startswith(b"\x1b"):
                print(f"ERROR {shown}: precompiled Lua bytecode, not source")
                errors += 1
                continue
            problem = check(source)
            if problem is not None:
                text = problem.decode("utf-8", "replace")
                if text.startswith("L:"):
                    text = text[2:]
                print(f"ERROR {shown}:{text}")
                errors += 1

    print(f"lua51check: {checked} file(s), {errors} error(s) ({version})")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
