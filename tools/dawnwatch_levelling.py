"""Dawnwatch 0.41.0 : the levelling gear for the My Gear page's easy upgrades. The user, 2026-12-19: "instead of 'bis and
pre-bis' being the first thing that comes up, i want current gear to be the first thing that comes up, and then i want
there to be a potential/easy upgrades section, that is dynamic and based on the players level/talents/situation ... it
would just help lower level players out if they could find easy ugprades from quests or dungeons near their level.
maybe even cheap blues on the auction house but i dont want to rely on world drops too much for lower levels".

Writes
  addons\\Dawnwatch_Data\\Levelling.lua   ns.Data.LEVELLING: every item a character may wear on the way to 60 (uncommon
                                         to epic, a required level of 60 or less, stats of its own), each with its
                                         slot, required level, item level, quality, kind, the classes that may wear
                                         it, its side, how it binds, where it comes from and its stats; the levelling
                                         weights of each spec and the spec each class levels as to start

From
  the game's own tables and AtlasLoot's lists, read as tools\\dawnwatch_gear.py reads them (its Game, sources(),
  usable() and stats are used as they are: one way of working out an item's numbers for both pages)

Left out
  items whose stats come from a random suffix ("of the Bear": each copy is its own; the page reads those it sees in the
  player's bags and quest log from the game), PvP rewards, raid loot, test items; an item that binds when picked up and
  that no list places (a quest reward, most likely: where it comes from is not known yet; Wowhead's quest pages are the
  way to add them, read in the user's Chrome)

Usage:  tools\\.venv\\Scripts\\python.exe -I tools\\dawnwatch_levelling.py [--check]
        --check : write nothing; say whether Levelling.lua is what this would write (exit 1 if not)
"""
import collections
import io
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dawnwatch_gear as G  # noqa: E402  (the tool beside this one)

OUT_LUA = os.path.join(G.ROOT, "addons", "Dawnwatch_Data", "Levelling.lua")
MADE = "2026-12-20"
TOP_LEVEL = 60          # the levels the page helps with: 1 to 59, and what a 58 or 59 can wear at 60
MAX_ITEM_LEVEL = 64     # above it: the raids' loot and the best of the pre-raid, the Gear Guide's
LEVEL_ARMOUR = 40       # hunters and shamans wear mail, warriors and paladins plate, from level 40 (the page applies it)
DUAL_WIELD_LEVEL = {1: 20, 3: 20, 4: 10}     # warriors, hunters: Dual Wield at 20; rogues at 10

# The spec each class levels as to start, before it has talents to say (the page offers the others): the class's usual
# way to level in classic, by what its guides say
START = {"WARRIOR": "arms-warrior", "PALADIN": "retribution-paladin", "HUNTER": "beast-mastery-hunter",
         "ROGUE": "combat-rogue", "PRIEST": "shadow-priest", "SHAMAN": "enhancement-shaman", "MAGE": "frost-mage",
         "WARLOCK": "affliction-warlock", "DRUID": "feral-dps-druid"}

# Stats as the page reads them: short words, in the order a line of stats is written
CODES = collections.OrderedDict([
    ("str", "s"), ("agi", "a"), ("sta", "t"), ("int", "i"), ("spi", "p"), ("ap", "ap"), ("feralap", "fap"), ("rap", "rap"),
    ("sp", "sp"), ("spelldmg", "sd"), ("heal", "h"), ("mp5", "mp"), ("hp5", "hp"), ("crit", "c"), ("hit", "x"),
    ("meleecrit", "mc"), ("meleehit", "mx"), ("spellcrit", "sc"), ("spellhit", "sx"), ("haste", "ha"), ("exp", "e"),
    ("def", "d"), ("dodge", "dg"), ("parry", "pa"), ("block", "b"), ("blockvalue", "bv"), ("armor", "ar"), ("bonusarmor", "ba"),
    ("res", "r"), ("allres", "rr"), ("holy", "ho"), ("fire", "fi"), ("nature", "na"), ("frost", "fr"), ("shadow", "sh"),
    ("arcane", "arc"), ("pen", "pe"), ("skill", "sk"), ("weapondmg", "wd"), ("health", "hl"), ("mana", "mn"),
])
FLAGS = ("use", "proc", "effect")      # an effect the score leaves out: written "fx1"
WEAPON_WEIGHTS = (("weapon_mh", "wmh"), ("weapon_oh", "woh"), ("weapon_2h", "wth"), ("weapon_r", "wr"))

# Where an item comes from, the easiest first when it has more than one
KIND_ORDER = ("dungeon", "crafted", "reputation", "quest", "other", "world")
BINDS = {1: 1, 2: 2, 3: 3}          # picked up, equipped, used; anything else: 0


def levelling_weights(weights, role):
    """A spec's weights for levelling: its own at 60, with what keeps a levelling character going counted more.
    Stamina at least 0.5 a point (every role takes the hits of questing alone); armour a little for everyone; for
    casters and healers spirit and intellect at least 0.5 (mana between fights)."""
    out = {}
    for name, value in weights.items():
        key = "def" if name == "def_" else name
        out[key] = value
    if role != "tank":
        out["sta"] = max(out.get("sta", 0), 0.5)
    out["armor"] = max(out.get("armor", 0), 0.02)
    if role in ("caster", "healer"):
        out["spi"] = max(out.get("spi", 0), 0.5)
        out["int"] = max(out.get("int", 0), 0.5)
    return out


def number(value):
    """A stat's amount as short as it goes: 12, 1.5, 0.07."""
    text = ("%.2f" % value).rstrip("0").rstrip(".")
    return text if text not in ("", "-0") else "0"


def stat_line(stats, weapon):
    parts = []
    for name, code in CODES.items():
        value = stats.get(name, 0)
        if value:
            parts.append(code + number(value))
    if weapon:
        parts.append("dps" + number(weapon[3]))
    if any(stats.get(flag) for flag in FLAGS):
        parts.append("fx1")
    return "".join(parts)


def levelling(game, where, item):
    """Gear for the way to 60: armour or a weapon, uncommon to epic, a required level of 60 or less, an item level of 64
    or less, stats of its own (not a random suffix), no PvP reward, not only raid loot, no test item."""
    row = game.sparse[item]
    if item not in game.item or game.item[item]["ClassID"] not in ("2", "4"):
        return False
    if int(row["OverallQualityID"]) not in (2, 3, 4) or int(row["RequiredLevel"]) > TOP_LEVEL:
        return False
    if not 5 <= int(row["ItemLevel"]) <= MAX_ITEM_LEVEL or int(row["InventoryType"]) not in G.INV_SLOT:
        return False
    if re.search(r"\bTest\b|^Monster - |\[PH\]|^OLD|Deprecated|^zz|Unused|^Bulk ", row["Display_lang"]):
        return False
    if game.random(item) or G.is_pvp(game, where, item):
        return False
    kinds = {kind for kind, _ in where.get(item, [])}
    if kinds and kinds <= {"raid", "raidmat", "fraid"}:
        return False
    if not kinds - {"raid", "raidmat", "fraid", "pvp"} and int(row["Bonding"]) != 2:
        return False            # bound when picked up and placed by no list: where it comes from is not known yet
    return True


def source_of(game, where, item):
    """(kind, text) of where an item comes from, the easiest first; a world drop that binds when equipped: ("world",
    "World drop")."""
    found = [(kind, text) for kind, text in where.get(item, []) if kind in KIND_ORDER]
    found.sort(key=lambda pair: KIND_ORDER.index(pair[0]))
    if found:
        return found[0]
    return "world", "World drop"


def class_bits(game, item):
    bits = 0
    for cls in G.CLASSES:
        if G.usable(game, cls, item):
            bits |= 1 << (cls - 1)
    return bits


def kind_of(game, item):
    """The armour's subclass (0 misc, 1 cloth, 2 leather, 3 mail, 4 plate, 6 shield, 7-9 relics) or 100 + the weapon's."""
    base = game.item[item]
    sub = int(base["SubclassID"])
    return sub if base["ClassID"] == "4" else 100 + sub


def build():
    game = G.Game()
    root = G.atlasloot_root()
    where, _, sides = G.sources(game, root)
    side_cache, ranks = {}, G.rank_sides(game)
    items, source_list, source_index = {}, [], {}
    counts = collections.Counter()
    for item in sorted(game.sparse):
        if not levelling(game, where, item):
            continue
        bits = class_bits(game, item)
        if not bits:
            continue
        row = game.sparse[item]
        kind, text = source_of(game, where, item)
        key = (kind, text)
        if key not in source_index:
            source_index[key] = len(source_list) + 1
            source_list.append(key)
        side = side_cache.setdefault(item, G.item_side(game, sides, item, ranks))
        stats, weapon = game.stats(item), game.weapon(item)
        required = int(row["RequiredLevel"]) or max(1, int(row["ItemLevel"]) - 5)
        items[item] = (G.INV_SLOT[int(row["InventoryType"])], required, int(row["ItemLevel"]), int(row["OverallQualityID"]),
                       kind_of(game, item), bits, {"Alliance": 1, "Horde": 2}.get(side, 0), BINDS.get(int(row["Bonding"]), 0),
                       source_index[key], stat_line(stats, weapon))
        counts[kind] += 1
    return game, items, source_list, counts


def lua_text(text):
    return G.lua_text(text)


def write_lua(game, items, source_list):
    lines = [
        "-- Dawnwatch: the levelling gear for My Gear's easy upgrades. Written by tools\\dawnwatch_levelling.py: do not edit",
        "-- by hand, run the tool again. Items and stats: the game's own tables (build 1.60.1.%d, with WoW Forever's" % G.BUILD,
        "-- hotfixes). Where an item comes from: AtlasLoot's lists (GPL v2), read as data.",
        "-- ITEMS[item] = { slot, required level, item level, quality, kind (armour subclass, or 100 + weapon subclass),",
        "--   classes (bits: 1 Warrior, 2 Paladin, 4 Hunter, 8 Rogue, 16 Priest, 64 Shaman, 128 Mage, 256 Warlock, 1024 Druid),",
        "--   side (1 Alliance, 2 Horde, 0 both), binds (1 picked up, 2 equipped, 3 used), source (SOURCES), stats }",
        "-- Stats : short words and amounts (CODES says which), dps = the weapon's damage per second, fx1 = an effect the",
        "-- score leaves out. Hit, crit and the like in percent.",
        "local ADDON, ns = ...",
        "",
        "-- handed to Dawnwatch, which takes it into its own data and clears this global",
        "DawnwatchData = DawnwatchData or {}",
        "DawnwatchData.LEVELLING = {",
        '\tMADE = "%s", BUILD = %d, LEVEL_ARMOUR = %d,' % (MADE, G.BUILD, LEVEL_ARMOUR),
        "\tCODES = { %s }," % ", ".join("%s = %s" % (code, lua_text(name)) for name, code in CODES.items()),
        "\tSTART = { %s }," % ", ".join("%s = %s" % (cls, lua_text(key)) for cls, key in sorted(START.items())),
        "\tROLES = { %s }," % ", ".join("[%s] = %s" % (lua_text(spec[0]), lua_text(spec[3])) for spec in G.SPECS),
        # what each class may wear and wield at 60 (the gear tool's tables), for an item the data does not have (one
        # in the bags or a quest's reward): armour subclasses, weapon subclasses; and the level each class that may
        # wields a weapon in its off hand learns it (Dual Wield: rogues 10, warriors and hunters 20)
        "\tARMOUR = { %s }," % ", ".join("%s = { %s }" % (G.CLASSES[c], ", ".join(str(s) for s in sorted(G.ARMOUR[c])))
                                         for c in sorted(G.CLASSES)),
        "\tWEAPONS = { %s }," % ", ".join("%s = { %s }" % (G.CLASSES[c], ", ".join(str(s) for s in sorted(G.WEAPONS[c])))
                                          for c in sorted(G.CLASSES)),
        "\tDUAL_WIELD = { %s }," % ", ".join("%s = %d" % (G.CLASSES[c], DUAL_WIELD_LEVEL[c]) for c in sorted(G.DUAL_WIELD)),
        "\tWEIGHTS = {",
    ]
    for key, cls, name, role, weights, reason in G.SPECS:
        levelled = levelling_weights(weights, role)
        parts = []
        for stat, code in CODES.items():
            if levelled.get(stat):
                parts.append("%s = %s" % (code, number(levelled[stat])))
        for weight, code in WEAPON_WEIGHTS:
            if levelled.get(weight):
                parts.append("%s = %s" % (code, number(levelled[weight])))
        lines.append("\t\t[%s] = { %s }," % (lua_text(key), ", ".join(parts)))
    lines.append("\t},")
    lines.append("\tSOURCES = {")
    for kind, text in source_list:
        lines.append("\t\t{ %s, %s }," % (lua_text(kind), lua_text(text)))
    lines.append("\t},")
    lines.append("\tITEMS = {")
    for item, entry in sorted(items.items()):
        slot, required, level, quality, kind, bits, side, binds, source, stats = entry
        lines.append("\t\t[%d] = { %s, %d, %d, %d, %d, %d, %d, %d, %d, %s }," % (
            item, lua_text(slot), required, level, quality, kind, bits, side, binds, source, lua_text(stats)))
    lines.append("\t},")
    lines.append("}")
    return "\n".join(lines) + "\n"


def main():
    game, items, source_list, counts = build()
    text = write_lua(game, items, source_list)
    if "--check" in sys.argv:
        same = os.path.exists(OUT_LUA) and io.open(OUT_LUA, encoding="utf-8", newline="").read() == text
        print("levelling data is " + ("up to date" if same else "OUT OF DATE: Levelling.lua"))
        return 0 if same else 1
    io.open(OUT_LUA, "w", encoding="utf-8", newline="\n").write(text)
    print("wrote %s: %d items, %d sources (%s), %d KB" % (
        os.path.relpath(OUT_LUA, G.ROOT), len(items), len(source_list),
        ", ".join("%s %d" % (kind, counts[kind]) for kind in KIND_ORDER if counts[kind]), len(text.encode("utf-8")) // 1024))
    return 0


if __name__ == "__main__":
    sys.exit(main())
