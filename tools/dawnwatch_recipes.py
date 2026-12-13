"""Dawnwatch 0.30.0 : every recipe of WoW Forever's professions, for the Crafters page's "Show unlearned".

The user (2026-12-05): "in the crafting part, we should make it to where every recipe shows when a checkbox is clicked
'show unlearned' or something like that. so that people can plan crafts even if the guild crafter is lacking".
A guildmate's Dawnwatch tells only the recipes they have learned; a recipe nobody in the guild has learned was known
nowhere. This writes them all, by number, for the page to show and the Plan to add up.

Writes
  addons\\Dawnwatch_Data\\Recipes.lua      ns.Data.RECIPES: each recipe's profession, skill to learn, the item it makes,
                                          how many one making gives, its materials and name; the names of the items
  docs\\dawnwatch-recipes-data.md         the report: sources, counts, where the two sources differ

From
  AtlasLoot (installed in the client, GPL v2): Data\\Profession.lua, its table for WoW Forever (PROFESSION_DATA.FOREVER):
      which recipes this game has, their profession and the skill to learn them; read as data and credited, nothing of
      its code is part of Dawnwatch. Its other tables (Classic, TBC, Wrath) are not read.
  tools\\data\\wowf-<build>\\*.csv, with hotfix\\*.csv on top (the rows WoW Forever's server sends, tools\\dawnwatch_hotfix.py):
      this game's own SpellName, SpellReagents, SpellEffect and ItemSparse. Where the game's tables have a recipe, its
      name, materials and the item it makes are the game's; AtlasLoot's only where they have nothing.

Usage:  python -I tools\\dawnwatch_recipes.py [--check]
        --check : write nothing; say whether the two files are what this would write (exit 1 if not)
"""
import collections
import csv
import io
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = 71139
DATA = os.path.join(ROOT, "tools", "data", "wowf-%d" % BUILD)
OUT_LUA = os.path.join(ROOT, "addons", "Dawnwatch_Data", "Recipes.lua")
OUT_DOC = os.path.join(ROOT, "docs", "dawnwatch-recipes-data.md")

# AtlasLoot's profession numbers -> the game's skill line (what Dawnwatch keeps professions under) and its name.
# 13 Poisons (the rogue's own skill, never a profession in Dawnwatch), 14 Jewelcrafting and 15 Inscription (not in
# WoW Forever) are left out.
PROFS = {
    1: (129, "First Aid"), 2: (164, "Blacksmithing"), 3: (165, "Leatherworking"), 4: (171, "Alchemy"),
    5: (182, "Herbalism"), 6: (185, "Cooking"), 7: (186, "Mining"), 8: (197, "Tailoring"), 9: (202, "Engineering"),
    10: (333, "Enchanting"), 11: (356, "Fishing"), 12: (393, "Skinning"),
}
LEFT_OUT = {13: "Poisons", 14: "Jewelcrafting", 15: "Inscription"}


def atlasloot_profession():
    config = io.open(os.path.join(ROOT, "wf.config.psd1"), encoding="utf-8").read()
    match = re.search(r"ClientRoot\s*=\s*'([^']+)'", config)
    root = os.path.join(match.group(1), "Interface", "AddOns", "AtlasLootClassic")
    path = os.path.join(root, "Data", "Profession.lua")
    if not os.path.exists(path):
        raise SystemExit("AtlasLoot is not installed in the client: %s" % path)
    toc = io.open(os.path.join(root, "AtlasLootClassic.toc"), encoding="utf-8", errors="replace").read()
    version = re.search(r"## Version:\s*(\S+)", toc)
    return io.open(path, encoding="utf-8", errors="replace").read(), version.group(1) if version else "?"


ROW = re.compile(r"^\s*\[(\d+)\]\s*=\s*\{(nil|\d+),(\d+),(\d+),(\d+),(\d+),\{([\d,\s]*)\},\{([\d,\s]*)\}(?:,(\d+))?\},?\s*(--.*)?$")


def block(text, opener):
    """The lines of the table that starts at `opener`, up to its closing brace."""
    start = text.index(opener)
    lines = text[start:].split("\n")[1:]
    out = []
    for line in lines:
        if re.match(r"^\s*}\s*,?\s*$", line):
            return out
        out.append(line)
    raise SystemExit("the table %r has no end" % opener)


def read_table(text, opener):
    """AtlasLoot's rows { createdItemID, prof, minLvl, lowLvl, highLvl, reagents{}, reagentsCount{}, numCreatedItems }:
    minLvl is the skill the recipe is learned at (orange), lowLvl where it turns yellow, highLvl grey (AtlasLoot shows
    them so; KinFolk's note on its own copy of the game's SkillLineAbility says the same of yellow and grey)."""
    rows, odd = {}, []
    for line in block(text, opener):
        if not line.strip() or line.strip().startswith("--"):
            continue
        match = ROW.match(line)
        if not match:
            odd.append(line.strip())
            continue
        spell, item, prof = int(match.group(1)), match.group(2), int(match.group(3))
        mats = [int(x) for x in match.group(7).replace(" ", "").split(",") if x]
        counts = [int(x) for x in match.group(8).replace(" ", "").split(",") if x]
        if len(mats) != len(counts):
            odd.append(line.strip())
            continue
        rows[spell] = {"item": 0 if item == "nil" else int(item), "prof": prof, "learn": int(match.group(4)),
                       "yellow": int(match.group(5)), "grey": int(match.group(6)),
                       "mats": list(zip(mats, counts)), "yield": int(match.group(9) or 1)}
    return rows, odd


def learn_skill(spell, row, classic):
    """The skill a recipe is learned at, and how it is known. WoW Forever's table says 1 for 1,100 recipes, most of
    them taught by trainers (whose skill to learn is the server's, in no client table): 1 there is often "not said".
    Known: WoW Forever's own number above 1; Classic's (AtlasLoot's Classic table) where WoW Forever kept the recipe's
    yellow and grey; 1 where both say 1 with the same colours. Else the skill it turns yellow at, marked approximate
    (a recipe is learned at or below it)."""
    if row["learn"] > 1:
        return row["learn"], "WoW Forever's table"
    old = classic.get(spell)
    if old and (old["yellow"], old["grey"]) == (row["yellow"], row["grey"]):
        return max(1, old["learn"]), "Classic's table, same colours"
    return max(1, row["yellow"]), None


def read_atlasloot(text):
    rows, odd = read_table(text, "PROFESSION_DATA.FOREVER = {")
    classic, _ = read_table(text, "PROFESSION_DATA.CLASSIC = {")
    new = set(int(x) for x in re.findall(r"\[(\d+)\]\s*=\s*true", "\n".join(block(text, "Profession.FOREVER_NEW = {"))))
    return rows, classic, new, odd


def table(name):
    rows = {}
    with open(os.path.join(DATA, name + ".csv"), encoding="utf-8", newline="") as handle:
        for row in csv.DictReader(handle):
            rows[int(row["ID"])] = row
    hot = os.path.join(DATA, "hotfix", name + ".csv")
    if os.path.exists(hot):
        with open(hot, encoding="utf-8", newline="") as handle:
            for row in csv.DictReader(handle):
                if row["HotfixStatus"] == "valid":
                    rows[int(row["ID"])] = row
                else:
                    rows.pop(int(row["ID"]), None)
    return rows


def read_game():
    names = {key: row["Name_lang"] for key, row in table("SpellName").items()}
    items = {key: row["Display_lang"] for key, row in table("ItemSparse").items()}
    reagents = {}
    for row in table("SpellReagents").values():
        spell = int(row["SpellID"])
        mats = [(int(row["Reagent_%d" % k]), int(row["ReagentCount_%d" % k])) for k in range(8) if int(row["Reagent_%d" % k] or 0) > 0]
        if spell not in reagents or mats:
            reagents[spell] = mats
    made = {}
    for row in table("SpellEffect").values():
        if row["Effect"] == "24" and int(row["EffectItemType"] or 0) > 0:
            spell = int(row["SpellID"])
            count = int(round(float(row["EffectBasePointsF"] or 0)))
            if spell not in made or int(row["EffectIndex"]) < made[spell][2]:
                made[spell] = (int(row["EffectItemType"]), max(1, count), int(row["EffectIndex"]))
    return names, items, reagents, made


def lua_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ") + '"'


def build():
    text, version = atlasloot_profession()
    atlas, classic, new, odd = read_atlasloot(text)
    names, items, reagents, made = read_game()
    recipes, notes = {}, collections.defaultdict(list)
    for spell, row in sorted(atlas.items()):
        if row["prof"] in LEFT_OUT:
            notes["left out: %s" % LEFT_OUT[row["prof"]]].append(spell)
            continue
        if row["prof"] not in PROFS:
            notes["left out: AtlasLoot's profession %d" % row["prof"]].append(spell)
            continue
        name = names.get(spell)
        if not name:
            notes["left out: the game has no spell of that number"].append(spell)
            continue
        mats = row["mats"]
        if spell in reagents and reagents[spell]:
            if sorted(reagents[spell]) != sorted(mats):
                notes["materials: the game's, AtlasLoot says otherwise"].append(spell)
            mats = reagents[spell]
        elif mats:
            notes["materials: AtlasLoot's (the game's tables have none)"].append(spell)
        item, count = row["item"], row["yield"]
        if spell in made:
            if item and made[spell][0] != item:
                notes["item made: the game's, AtlasLoot says otherwise"].append(spell)
            item = made[spell][0]
            if made[spell][1] != count and made[spell][1] > 1:
                count = made[spell][1]
        skill, how = learn_skill(spell, row, classic)
        notes["skill to learn: " + (how or "not said; the skill it turns yellow at, marked ~")].append(spell)
        recipes[spell] = {"prof": PROFS[row["prof"]][0], "skill": skill, "about": how is None, "item": item, "yield": count,
                          "mats": mats, "name": name, "new": spell in new}
    wanted = set()
    for recipe in recipes.values():
        wanted.update(item for item, _ in recipe["mats"])
        if recipe["item"]:
            wanted.add(recipe["item"])
    item_names = {item: items[item] for item in sorted(wanted) if items.get(item)}
    missing_items = sorted(item for item in wanted if not items.get(item))
    return recipes, item_names, missing_items, notes, odd, version


def write_lua(recipes, item_names, version):
    out = [
        "-- Dawnwatch: every recipe of WoW Forever's professions, for the Crafters page's Show unlearned and the Plan.",
        "-- Written by tools\\dawnwatch_recipes.py from AtlasLoot's table for WoW Forever (%s, GPL v2: which recipes," % version,
        "-- their profession and skill; read as data) and the game's own tables of build 1.60.1.%d with WoW Forever's" % BUILD,
        "-- hotfixes (names, materials, the item made). Do not edit by hand: run the tool again.",
        "local ADDON, ns = ...",
        "",
        "-- handed to Dawnwatch, which takes it into its own data and clears this global as soon as this addon has loaded",
        "DawnwatchData = DawnwatchData or {}",
        "DawnwatchData.RECIPES = {",
        "\t-- the profession's number (the game's skill line) -> its name",
        "\tprofs = {",
    ]
    for prof, name in sorted(PROFS.values()):
        out.append("\t\t[%d] = %s," % (prof, lua_string(name)))
    out += ["\t},",
            "\t-- [recipe] = { profession, skill to learn it, the item it makes (0: none), how many one making gives,",
            "\t--              its materials \"item:count,...\", its name, 1 : the skill is where it turns yellow (not said) }",
            "\tlist = {"]
    order = sorted(recipes.items(), key=lambda kv: (kv[1]["prof"], kv[1]["skill"], kv[0]))
    for spell, r in order:
        mats = ",".join("%d:%d" % (item, count) for item, count in r["mats"])
        out.append("\t\t[%d] = { %d, %d, %d, %d, %s, %s%s }," % (spell, r["prof"], r["skill"], r["item"], r["yield"], lua_string(mats),
                                                               lua_string(r["name"]), ", 1" if r["about"] else ""))
    out += ["\t},", "\t-- [item] = its name, for the materials and what is made (the game's own name comes first in the game)", "\titems = {"]
    for item, name in sorted(item_names.items()):
        out.append("\t\t[%d] = %s," % (item, lua_string(name)))
    out += ["\t},", "}", ""]
    return "\n".join(out)


def write_doc(recipes, item_names, missing_items, notes, odd, version):
    by_prof = collections.Counter(r["prof"] for r in recipes.values())
    no_mats = sum(1 for r in recipes.values() if not r["mats"])
    new = sum(1 for r in recipes.values() if r["new"])
    names = dict(PROFS.values())
    out = [
        "# Dawnwatch: every recipe of WoW Forever",
        "",
        "Written by `tools\\dawnwatch_recipes.py`; do not edit by hand. Read by the Crafters page's **Show unlearned** and",
        "by the Plan (0.30.0): a recipe nobody in the guild has learned is shown, with its materials, and can be planned.",
        "",
        "## Sources",
        "",
        "- **AtlasLoot** %s, as installed in the client (GPL v2): its table for WoW Forever in `Data\\Profession.lua`" % version,
        "  (`PROFESSION_DATA.FOREVER`) says which recipes the game has, their profession and the skill to learn them. Read",
        "  as data and credited; nothing of its code is part of Dawnwatch.",
        "- **The skill to learn a recipe**: WoW Forever's table says 1 for about 1,100 recipes, most of them taught by",
        "  trainers, whose skill to learn is kept by the server and is in no table of the client. So: WoW Forever's own",
        "  number where it is above 1; AtlasLoot's Classic table's where WoW Forever kept the recipe's yellow and grey",
        "  levels (the same tuning); else the skill it turns yellow at, which the page marks `~` (a recipe is learned at",
        "  or below it). WoW Forever retuned many old recipes, so Classic's number is not taken where the colours differ.",
        "- **The game's own tables**, build 1.60.1.%d as wago.tools serves them, with the rows WoW Forever's server sends" % BUILD,
        "  on top (`tools\\dawnwatch_hotfix.py`): names (`SpellName`, `ItemSparse`), materials (`SpellReagents`) and the",
        "  item made (`SpellEffect`). Where they have a recipe, theirs is used; AtlasLoot's only where they have nothing.",
        "- In the game, the game's own (and localized) names come first; the names here are what shows until the game has",
        "  loaded an item, and what a search for an unlearned recipe or its materials reads.",
        "",
        "## Counts",
        "",
        "%d recipes (%d new in WoW Forever by AtlasLoot's mark), %d of them with no materials; %d item names." % (len(recipes), new, no_mats, len(item_names)),
        "",
        "| Profession | Recipes |",
        "|---|---|",
    ]
    for prof in sorted(by_prof, key=lambda p: names[p]):
        out.append("| %s (%d) | %d |" % (names[prof], prof, by_prof[prof]))
    out += ["", "## Where the sources differ, and what was left out", ""]
    if not notes:
        out.append("Nowhere.")
    for note in sorted(notes):
        spells = notes[note]
        shown = ", ".join("%s (%d)" % (recipes[s]["name"], s) if s in recipes else str(s) for s in spells[:12])
        out.append("- **%s**: %d. %s%s" % (note, len(spells), shown, " ..." if len(spells) > 12 else ""))
    if missing_items:
        out.append("- **Items with no name in the game's tables**: %d (the game names them when it has loaded them). %s%s"
                   % (len(missing_items), ", ".join(str(i) for i in missing_items[:20]), " ..." if len(missing_items) > 20 else ""))
    if odd:
        out.append("- **Lines of AtlasLoot's table not read**: %d. %s" % (len(odd), "; ".join(odd[:5])))
    out.append("")
    return "\n".join(out)


def main():
    check = "--check" in sys.argv[1:]
    recipes, item_names, missing_items, notes, odd, version = build()
    files = {OUT_LUA: write_lua(recipes, item_names, version), OUT_DOC: write_doc(recipes, item_names, missing_items, notes, odd, version)}
    stale = []
    for path, text in files.items():
        old = io.open(path, encoding="utf-8", newline="").read() if os.path.exists(path) else None
        if old != text:
            stale.append(path)
            if not check:
                with io.open(path, "w", encoding="utf-8", newline="\n") as handle:
                    handle.write(text)
    print("%d recipes, %d item names, %d items without a name; %s" % (len(recipes), len(item_names), len(missing_items),
          ("out of date: " + ", ".join(os.path.relpath(p, ROOT) for p in stale)) if check and stale else
          ("wrote " + ", ".join(os.path.relpath(p, ROOT) for p in stale) if stale else "nothing changed")))
    for note in sorted(notes):
        print("  %s: %d" % (note, len(notes[note])))
    if odd:
        print("  lines not read: %d" % len(odd))
    return 1 if check and stale else 0


if __name__ == "__main__":
    sys.exit(main())
