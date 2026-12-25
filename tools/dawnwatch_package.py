#!/usr/bin/env python3
"""Pack Dawnwatch into a zip to hand to guildmates.

Usage (from the workspace root):
    tools\\.venv\\Scripts\\python.exe -I tools\\dawnwatch_package.py [--release]

--release (0.40.1 : the release workflow, for the zip that goes to GitHub and CurseForge) writes
"ns.RELEASED = true" into the zip's Core/Config.lua, where the workspace says false : a copy from that zip tells
guildmates it came packed for a release, and older copies that hear it ask their players to update. Leave it off
for a zip handed round by hand.

Writes dist\\Dawnwatch-<version>.zip. In the zip : the folders Dawnwatch and Dawnwatch_Data (0.31.0 : the recipe list
and the Gear Guide, loaded only when a page needs them) at the root, as they lie in addons\\, and nothing else : the
shape CurseForge takes (no file at the top level, folders named as their TOCs, an entry for every folder). The other
addons of this workspace are not packed. Both TOCs must give the same version.
Nothing but the addon's own kinds of file goes in ; any other file in the folder stops the packing, so that
nothing strays into it. Every file the TOC names must be there, and every Lua file there must be named by
the TOC. The zip is read back and compared with the folder, file by file, before this says it is done.
"""
import hashlib
import os
import re
import sys
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
ADDON = "Dawnwatch"
DATA = "Dawnwatch_Data"
FOLDER = os.path.join(ROOT, "addons", ADDON)
OUT = os.path.join(ROOT, "dist")
KINDS = {".lua", ".toc", ".tga", ".txt", ""}   # "" : LICENSE has no extension
NEEDED = {
    ADDON: ["Dawnwatch.toc", "README.txt", "LICENSE", "LICENSE-ART.txt", "Media/crest.tga", "Media/icon.tga", "Media/header.tga", "Media/pin_rally.tga",
            "Media/pin_camp.tga", "Media/pin_site.tga", "Media/pin_mate.tga", "Media/pin_ring.tga"],
    DATA: ["Dawnwatch_Data.toc", "README.txt", "Recipes.lua", "GearGuide.lua", "Levelling.lua", "Consumables.lua"],
}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def toc(addon=ADDON):
    version, files = None, []
    with open(os.path.join(ROOT, "addons", addon, addon + ".toc"), encoding="utf-8-sig") as handle:
        for line in handle:
            line = line.strip()
            if line.startswith("## Version:"):
                version = line.split(":", 1)[1].strip()
            elif line and not line.startswith("#"):
                files.append(line.replace("\\", "/"))
    return version, files


def gather(addon):
    """The addon's files : { "inner/path": bytes }, or None (said why) when one is not a file an addon ships."""
    found = {}
    top = os.path.join(ROOT, "addons", addon)
    for folder, _, names in os.walk(top):
        for name in names:
            path = os.path.join(folder, name)
            inner = os.path.relpath(path, top).replace(os.sep, "/")
            if name.startswith(".") or os.path.splitext(name)[1].lower() not in KINDS:
                print("stopped: %s/%s is not a file an addon ships" % (addon, inner))
                return None
            with open(path, "rb") as handle:
                found[inner] = handle.read()
    return found


def main():
    release = "--release" in sys.argv[1:]
    version, listed = toc()
    data_version, data_listed = toc(DATA)
    if not version:
        print("no ## Version in the TOC")
        return 1
    found, data_found = gather(ADDON), gather(DATA)
    if found is None or data_found is None:
        return 1
    problems = []
    for addon, files, names in ((ADDON, found, listed), (DATA, data_found, data_listed)):
        for name in names + NEEDED[addon]:
            if name not in files:
                problems.append("missing: %s/%s" % (addon, name))
        for name in files:
            if name.endswith(".lua") and name not in names:
                problems.append("not named by the TOC: %s/%s" % (addon, name))
    if data_version != version:
        problems.append("Dawnwatch.toc says %s and Dawnwatch_Data.toc says %s" % (version, data_version))
    version_in_code = None
    for line in found["Core/Config.lua"].decode("utf-8").splitlines():
        if line.startswith("ns.VERSION"):
            version_in_code = line.split('"')[1]
    if version_in_code != version:
        problems.append("the TOC says %s and Core/Config.lua says %s" % (version, version_in_code))
    # the workspace's copy is never marked as a release ; only --release marks the zip's
    marks = re.findall(rb"^ns\.RELEASED = (\w+)\r?$", found["Core/Config.lua"], re.M)
    if marks != [b"false"]:
        problems.append("Core/Config.lua must have the one line ns.RELEASED = false (found %s)" % [m.decode() for m in marks])
    for name in list(found) + list(data_found):
        if os.path.splitext(name)[1] == "" and os.path.basename(name) != "LICENSE":
            problems.append("a file without an ending that is not LICENSE: " + name)
    if "LICENSE" in found:
        toc_text = found["Dawnwatch.toc"].decode("utf-8-sig")
        author = re.search(r"^## Author:\s*(.+?)\s*$", toc_text, re.M)
        holder = re.search(r"^Copyright \(c\) \d{4} (.+?)\s*$", found["LICENSE"].decode("utf-8"), re.M)
        art = re.search(r"^Copyright \(c\) \d{4} (.+?)\. All rights reserved\.\s*$", found.get("LICENSE-ART.txt", b"").decode("utf-8"), re.M)
        if not (author and holder and art) or not (author.group(1) == holder.group(1) == art.group(1)):
            problems.append("the TOC's author, LICENSE and LICENSE-ART.txt do not name the same holder")
    if problems:
        print("stopped:\n  " + "\n  ".join(problems))
        return 1

    if release:
        found["Core/Config.lua"] = re.sub(rb"^ns\.RELEASED = false(\r?)$", rb"ns.RELEASED = true\1", found["Core/Config.lua"], count=1, flags=re.M)
    every = {}
    for name, data in found.items():
        every[ADDON + "/" + name] = data
    for name, data in data_found.items():
        every[DATA + "/" + name] = data
    os.makedirs(OUT, exist_ok=True)
    target = os.path.join(OUT, "%s-%s.zip" % (ADDON, version))
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as archive:
        folders = set()
        for name in sorted(every):
            # every folder gets an entry of its own before its first file, as 7-Zip and the addon packagers
            # write them : a checker that lists the folders of an archive then finds them
            parts = name.split("/")[:-1]
            for depth in range(1, len(parts) + 1):
                folder = "/".join(parts[:depth]) + "/"
                if folder not in folders:
                    folders.add(folder)
                    archive.writestr(zipfile.ZipInfo(folder), b"")
            archive.writestr(name, every[name])
    with zipfile.ZipFile(target) as archive:
        names = [name for name in archive.namelist() if not name.endswith("/")]
        if sorted(names) != sorted(every):
            print("stopped: the zip does not hold what the folders hold")
            return 1
        for name in every:
            if digest(archive.read(name)) != digest(every[name]):
                print("stopped: %s differs in the zip" % name)
                return 1
        roots = sorted(set(name.split("/")[0] for name in names))
    with open(target, "rb") as handle:
        packed = handle.read()
    print("packed %s%s" % (os.path.relpath(target, ROOT), " (marked as a release)" if release else ""))
    print("  %d files, %d bytes, at its root: %s" % (len(every), len(packed), ", ".join(roots)))
    print("  sha256 %s" % digest(packed))
    return 0


if __name__ == "__main__":
    sys.exit(main())
