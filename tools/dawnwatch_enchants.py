"""Dawnwatch 0.25.0 : write addons\\Dawnwatch\\Data\\Enchants.lua, the names of the permanent enchants of this build.

The Gear page shows each worn item's enchant by name, as the game's own tooltip does ("Enchanted: Crusader"). An
item link carries the enchant's number only (item:ID:ENCHANT:...), and this build gives an addon no call that turns
that number into its name. So the names are taken here from the client's own data tables, as wago.tools serves
them for build 1.60.1.71037 (tools\\data\\wowf-71037, saved earlier):

  SpellEffect.csv           every spell effect ; Effect 53 is "enchant an item, for good", EffectMiscValue_0 the
                            enchant's number. Enchanting's recipes, the armour kits, the scopes, Zul'Gurub's and the
                            Argent Dawn's head, leg and shoulder enchants all enchant this way.
  SpellItemEnchantment.csv  each enchant's number and name (Name_lang) : the very text the tooltip shows, its
                            placeholders filled in as the tooltip fills them (see resolve below).
  SpellName.csv             spells' names, for the few enchants named by a spell's description.

Temporary enchants (oils, stones, poisons : Effect 54) never appear in a link, and are left out.

Usage:  tools\\.venv\\Scripts\\python.exe -I tools\\dawnwatch_enchants.py [--check]
        --check : write nothing, only say whether the file on disk is what this would write.
"""
import csv
import io
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "tools", "data", "wowf-71037")
OUT = os.path.join(ROOT, "addons", "Dawnwatch", "Data", "Enchants.lua")
ENCHANT_ITEM = "53"


def rows(name):
    with open(os.path.join(DATA, name), encoding="utf-8", newline="") as handle:
        return list(csv.DictReader(handle))


def lua_text(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def number_text(value):
    value = float(value)
    return str(int(round(value))) if abs(value - round(value)) < 1e-6 else ("%g" % value)


# A name may hold the game's placeholders, filled in when the tooltip is drawn:
#   $k1 $k2 $k3      the enchant's own first, second, third value (SpellItemEnchantment EffectPointsMin_0..2)
#   $123456M1, s2    a value of another spell: its first, second ... effect (SpellEffect EffectBasePointsF)
#   $@spelldesc123   the whole text is that spell's description (WoW Forever's Tinker enchants): too long for one
#                    line under an item, so the spell's name stands for it (SpellName), "Tinker: Teleport"
def resolve(name, enchant, spell_values, spell_names):
    whole = re.match(r"^\$@spelldesc(\d+)$", name)
    if whole:
        if not spell_names.get(whole.group(1)):
            raise SystemExit("enchant %s: %s names a spell not in SpellName.csv" % (enchant["ID"], name))
        return spell_names[whole.group(1)]
    def own(match):
        return number_text(enchant["EffectPointsMin_%d" % (int(match.group(1)) - 1)] or 0)

    def other(match):
        value = spell_values.get((match.group(1), int(match.group(3)) - 1))
        if value is None:
            raise SystemExit("enchant %s: %s names a spell value not in SpellEffect.csv" % (enchant["ID"], match.group(0)))
        return number_text(value)
    name = re.sub(r"\$k([1-3])", own, name)
    name = re.sub(r"\$(\d+)([mMsS])(\d)", other, name)
    if "$" in name:
        raise SystemExit("enchant %s: a placeholder this tool does not know: %r" % (enchant["ID"], name))
    return name


def build():
    effects = rows("SpellEffect.csv")
    spell_values = {(row["SpellID"], int(row["EffectIndex"])): row["EffectBasePointsF"] for row in effects}
    spell_names = {row["ID"]: row["Name_lang"] for row in rows("SpellName.csv")}
    enchants = {int(row["ID"]): row for row in rows("SpellItemEnchantment.csv") if row["Name_lang"]}
    wanted = set()
    for row in effects:
        if row["Effect"] == ENCHANT_ITEM:
            number = int(row["EffectMiscValue_0"] or 0)
            if number > 0:
                wanted.add(number)
    missing = sorted(number for number in wanted if number not in enchants)
    kept = sorted(number for number in wanted if number in enchants)
    names = {number: resolve(enchants[number]["Name_lang"], enchants[number], spell_values, spell_names) for number in kept}
    lines = [
        "-- Dawnwatch: the names of this build's permanent enchants, by number, as its tooltips show them.",
        "-- Written by tools\\dawnwatch_enchants.py from the client's own data tables (SpellEffect, SpellItemEnchantment;",
        "-- build 1.60.1.71037, as served by wago.tools). Do not edit by hand: run the tool again.",
        "local ADDON, ns = ...",
        "",
        "ns.Data = ns.Data or {}",
        "ns.Data.ENCHANTS = {",
    ]
    for number in kept:
        lines.append("\t[%d] = %s," % (number, lua_text(names[number])))
    lines.append("}")
    lines.append("")
    return "\n".join(lines), kept, missing


def main():
    text, kept, missing = build()
    if "--check" in sys.argv:
        current = io.open(OUT, encoding="utf-8", newline="").read() if os.path.exists(OUT) else None
        print("Data\\Enchants.lua is " + ("up to date" if current == text else "OUT OF DATE"))
        return 0 if current == text else 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    io.open(OUT, "w", encoding="utf-8", newline="\n").write(text)
    print("wrote %s: %d enchants (%d numbers without a name left out)" % (os.path.relpath(OUT, ROOT), len(kept), len(missing)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
