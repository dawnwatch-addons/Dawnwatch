"""Dawnwatch 0.45.0 : the consumables page's data. For every spec, each kind of consumable a character can have up at
once (flask, an elixir per stat, food, drink, weapon...) with its items best first, for each race.

Writes  addons\\Dawnwatch_Data\\Consumables.lua
From    the game's own tables (tools\\data\\wowf-<build>, as tools\\dawnwatch_gear.py reads them), AtlasLoot's lists (which
        profession makes an item) and tools\\data\\gear-guides\\method-consumables.txt (which items each of Method.gg's
        consumables pages names: item numbers only, shown as a mark, never as the order)

The order : an item's effect times the spec's weights, the same the Gear Guide scores gear by, with the race's racials.
  - An elixir's slot counts that slot's stat alone: its other stats are another slot's.
  - Critical strike from two elixirs does not add up (Method.gg's paladin pages), so one elixir slot counts it: the one
    that makes the whole set worth most.
  - Hit counts half from a flask (the gear brings most of the hit a spec aims for), whole for those who dual wield.
  - What a number cannot say (a potion's healing, a poison, an explosive, a chance on hit) is in a written order.

Usage:  tools\\.venv\\Scripts\\python.exe -I tools\\dawnwatch_consumables.py [--check]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dawnwatch_gear as G  # noqa: E402

OUT = os.path.join(G.ROOT, "addons", "Dawnwatch_Data", "Consumables.lua")
METHOD = os.path.join(G.ROOT, "tools", "data", "gear-guides", "method-consumables.txt")
MADE = "2026-12-24"
ELIXIR_STATS = ("STR", "AGI", "INT", "SPI")
DUAL = {"fury-warrior", "assassination-rogue", "combat-rogue", "subtlety-rogue"}
CLASS_OF = {1: "WARRIOR", 2: "PALADIN", 3: "HUNTER", 4: "ROGUE", 5: "PRIEST", 7: "SHAMAN", 8: "MAGE", 9: "WARLOCK", 11: "DRUID"}

# key, group, label, what the page says of it, the stats that count there (None: all), the items to rank
SLOTS = [
    ("FLASK", "Flask", "Flask", "One flask at a time. It lasts 2 hours, through death, and works beside elixirs. The Natural flasks give only their Stamina outside Mount Hyjal, Hyjal Summit and the Barrow Deeps.", None,
     [13510, 13511, 13512, 13513, 274273, 274274, 274275, 274276]),
    ("STR", "Elixirs", "Strength", "One Strength elixir or juju at a time.", {"str"}, [12451, 250351, 9206, 250350, 13453, 250349]),
    ("AGI", "Elixirs", "Agility", "One Agility elixir at a time.", {"agi"}, [13452, 250328, 9187, 250350, 8949]),
    ("INT", "Elixirs", "Intellect", "One Intellect elixir or juju at a time.", {"int"}, [12458, 250337, 250328, 9179, 13447, 250354]),
    ("SPI", "Elixirs", "Spirit", "One Spirit elixir at a time.", {"spi"}, [250338, 250348, 250347, 13447, 250346]),
    ("SPELL", "Elixirs", "Spell damage", "Spell damage of every school.", {"spelldmg"}, [13454, 9155]),
    ("SCHOOL", "Elixirs", "School damage", "Damage of one school, beside the elixir for every school.",
     {"holy", "fire", "nature", "frost", "shadow"}, [9264, 21546, 250343, 17708, 6373]),
    ("HEAL", "Elixirs", "Healing", "Healing done.", {"heal"}, [250333, 250332, 250331]),
    ("MP5", "Elixirs", "Mana regen", "Mana every 5 seconds.", {"mp5"}, [250341, 20007, 250336, 250340]),
    ("AP", "Elixirs", "Attack power", "Juju Might or a firewater: one of them at a time.", {"ap", "rap"}, [12460, 246948, 12820]),
    ("HEALTH", "Elixirs", "Health", "Elixir of the Phalanx does the work of this slot and of Armor.", {"health", "sta"},
     [250329, 250335, 250334, 13453, 3825]),
    ("ARMOR", "Elixirs", "Armor", "Elixir of the Phalanx does the work of this slot and of Health.", {"armor"}, [250329, 13445, 8951]),
    ("HP5", "Elixirs", "Health regen", "Health every 5 seconds.", {"hp5"}, [20004, 3826, 250336]),
    ("BLASTED", "Elixirs", "Blasted Lands", "One of the Blasted Lands potions at a time, beside the elixirs. Bound to you when picked up.",
     None, [8410, 8412, 8423, 8424, 8411]),
    ("FOOD", "Food and drink", "Food", "One Well Fed at a time: eat for 10 seconds.", None,
     [250070, 250071, 20452, 250072, 250069, 13934, 13932, 13928, 13929, 13935, 13933, 13931, 249870, 249869, 249876, 250066,
      250067, 250075, 250068, 250081, 16766, 17222, 18045, 13927]),
    ("DRINK", "Food and drink", "Alcohol", "Beside your food. It makes your character drunk.", None, [21151, 18269, 21114, 18284]),
    ("CHILI", "Food and drink", "Extra effect", "A chance on hit, beside your food: eat Dragonbreath Chili after it, or it is lost.", "order", None),
    ("WEAPON", "Weapon", "Weapon", "One oil, stone or poison on each weapon.", None, None),
    ("SCROLL", "Weapon", "Scroll", "May not add to a class's buff of the same stat.", None,
     [10310, 10309, 10308, 10306, 10307, 10305, 277493, 277500, 277501, 277502]),
    ("COMBAT", "In the fight", "Combat potion", "All potions share a 2 minute cooldown.", None,
     [13442, 250943, 250942, 250937, 250936, 250949, 250948, 13455, 4623]),
    ("HEALTHPOT", "In the fight", "Healing potion", "Shares the potions' cooldown.", "order", None),
    ("MANAPOT", "In the fight", "Mana potion", "Shares the potions' cooldown.", "order", None),
    ("RUNE", "In the fight", "Rune or stone", "A cooldown of its own, beside the potions; runes, healthstones and teas share it.", "order", None),
    ("GUARD", "In the fight", "Protection", "For the fight that asks for it. Shares the potions' cooldown.", "order", None),
    ("BOMB", "In the fight", "Explosive", "Explosives share a cooldown of their own.", "order", None),
]
GROUPS = ["Flask", "Elixirs", "Food and drink", "Weapon", "In the fight"]
OILS = [20749, 20750, 20748, 20747]
STONES = [18262, 12643, 12404]
ON_HIT = [3829, 3824]
# in the game's tables and AtlasLoot's cooking list, but left over from another season as far as the guides show
UNSURE = [238637, 238638, 238639]

# effects the item's own spell does not hold as numbers (an enchant on the weapon, a value the server works out)
EXTRA = {
    274273: {"hit": 2}, 274274: {"crit": 2}, 274275: {"exp": 2}, 274276: {"haste": 2},
    20749: {"spelldmg": 36, "heal": 36, "spellcrit": 1}, 20750: {"spelldmg": 24, "heal": 24},
    20748: {"mp5": 15, "heal": 30}, 20747: {"mp5": 10, "heal": 20},
    18262: {"crit": 2}, 12643: {"weapondmg": 8}, 12404: {"weapondmg": 8},
    277500: {"fire": 20}, 277501: {"frost": 20}, 277502: {"spellcrit": 1},
}
# words for what the numbers leave out, after them
WORDS = {
    274273: "hit only in Hyjal, Barrow Deeps",
    274274: "crit only in Hyjal, Barrow Deeps",
    274275: "expertise only in Hyjal, Barrow Deeps",
    274276: "haste only in Hyjal, Barrow Deeps",
    18262: "melee weapons", 12643: "maces, staves and other blunt weapons", 12404: "swords, axes, daggers and other edged weapons",
    3829: "10% chance of a Frostbolt on hit", 3824: "15% chance of a Shadow Bolt on hit",
    8928: "a chance of Nature damage on hit", 8927: "the rank below", 20844: "poison that stacks on the target", 8985: "the rank below",
    10918: "less healing on the target", 12217: "a chance to breathe fire on what you strike", 9088: "a disease on those who strike you: they take more damage",
    13442: "60 rage too", 241650: "3500 health, then 75% of it lost again over time", 18253: "2000 health and 1600 mana",
    13446: "1750 health", 3928: "1000 health", 13444: "1800 mana", 13443: "1200 mana", 6149: "800 mana",
    20520: "1200 mana for 800 health", 12662: "1200 mana for 800 health", 8008: "1100 mana, at no cost", 11952: "531 health and 425 mana",
    9421: "1800 health", 11951: "1000 health", 7676: "100 energy",
    13457: "absorbs 2600 fire damage", 13458: "absorbs 2600 nature damage", 13459: "absorbs 2600 shadow damage",
    13456: "absorbs 2600 frost damage", 13461: "absorbs 2600 arcane damage",
    5634: "no stun or root can land for 30 seconds", 20008: "breaks stuns and roots, and stops them for 5 seconds",
    3387: "no physical attack can hit you for 6 seconds",
    10646: "600 fire damage around you, 500 to you; needs Engineering", 260817: "450 fire damage and a 3 second stun; anyone can throw it",
    18641: "400 fire damage; needs Engineering", 260814: "400 fire damage; anyone can throw it", 15993: "400 fire damage and a 3 second stun; needs Engineering",
    277493: "a cat familiar", 13510: None,
}
CLASSIC = " (as in Classic)"
SOURCE = {
    12451: "Winterspring, for E'ko" + CLASSIC, 12460: "Winterspring, for E'ko" + CLASSIC, 12458: "Winterspring, for E'ko" + CLASSIC,
    12820: "Winterfall furbolgs, Winterspring" + CLASSIC, 21151: "Fishing" + CLASSIC, 21114: "Vendors at holidays" + CLASSIC,
    18253: "Alchemy" + CLASSIC, 12662: "Demons" + CLASSIC, 9421: "Any warlock", 11951: "Felwood" + CLASSIC, 11952: "Felwood" + CLASSIC,
    8008: "Conjured by you", 13446: "Alchemy or First Aid", 3928: "Alchemy or First Aid",
}
for item in (8410, 8411, 8412, 8423, 8424):
    SOURCE[item] = "Quests in the Blasted Lands" + CLASSIC
for item in (10310, 10309, 10308, 10306, 10307, 10305):
    SOURCE[item] = "Drops across the world" + CLASSIC

MISC_STAT = {0: "str", 1: "agi", 2: "sta", 3: "int", 4: "spi"}
AURA = {34: "health", 418: "mana", 674: "armor", 85: "mp5", 161: "hp5", 99: "ap", 124: "rap", 135: "heal", 290: "crit"}
LABEL = [("str", "%g Strength"), ("agi", "%g Agility"), ("sta", "%g Stamina"), ("int", "%g Intellect"), ("spi", "%g Spirit"),
         ("health", "%g health"), ("mana", "%g mana"), ("armor", "%g armor"), ("ap", "%g attack power"), ("rap", "%g ranged attack power"),
         ("spelldmg", "%g spell damage"), ("heal", "%g healing"), ("holy", "%g Holy damage"), ("fire", "%g Fire damage"),
         ("nature", "%g Nature damage"), ("frost", "%g Frost damage"), ("shadow", "%g Shadow damage"), ("arcane", "%g Arcane damage"),
         ("mp5", "%g mana every 5 sec"), ("hp5", "%g health every 5 sec"), ("weapondmg", "%g weapon damage"), ("allres", "%g to every resistance"),
         ("crit", "%g%% crit"), ("spellcrit", "%g%% spell crit"), ("hit", "%g%% hit"), ("exp", "%g%% expertise"), ("haste", "%g%% haste")]


def effects(game, item):
    """What an item gives : {stat: amount}. A meal's Well Fed is a spell of its own, its amount in the meal's."""
    out = {}

    def take(row, value):
        aura, misc = int(row["EffectAura"]), int(row["EffectMiscValue_0"])
        if aura == 29:
            stats = [MISC_STAT[misc]]
        elif aura == 13:
            stats = ["spelldmg"] if misc == 126 else [G.SCHOOLS[misc]] if misc in G.SCHOOLS else []
        elif aura == 22:
            stats = ["allres"] if misc == 126 else []
        else:
            stats = [AURA[aura]] if aura in AURA else []
        for stat in stats:
            out[stat] = out.get(stat, 0) + value
    for link in game.links.get(item, []):
        effect = game.item_effect.get(link)
        for row in game.spell_effects.get(int(effect["SpellID"]), []) if effect else []:
            if row["Effect"] != "6":
                continue
            if row["EffectAura"] in ("227", "23"):
                for inner in game.spell_effects.get(int(row["EffectTriggerSpell"]), []):
                    if inner["Effect"] == "6":
                        take(inner, float(row["EffectBasePointsF"]) if row["EffectAura"] == "227" else float(inner["EffectBasePointsF"]))
            else:
                take(row, float(row["EffectBasePointsF"]))
    out.update(EXTRA.get(item, {}))
    return out


def words(stats, item):
    shown = dict(stats)
    if shown.get("rap") == shown.get("ap"):
        shown.pop("rap", None)
    parts = [text % shown[stat] if not text.startswith("%g") or shown[stat] < 0 else "+" + text % shown[stat] for stat, text in LABEL if shown.get(stat)]
    if WORDS.get(item):
        parts.append(WORDS[item])
    return ", ".join(parts)


def weigh(weights, role, key, race_hit=0.0):
    """The weights a consumable's effects are counted by : the gear's, with what gear does not carry worked out."""
    w = dict(weights)
    w.setdefault("health", w.get("sta", 0) / 10)
    # a full mana bar is worth what the intellect for it is to who lives by it, little to who also fights
    w["mana"] = w.get("int", 0) / 15 if role in ("caster", "healer") else 0.005 if w.get("int") else 0
    w["armor"] = max(w.get("armor", 0), w.get("bonusarmor", 0)) if role == "tank" else 0
    w["hp5"] = 1.0 if role == "tank" else 0
    if role == "healer":
        w["spelldmg"] = 0
    else:
        w.setdefault("spelldmg", w.get("sp", 0))
        w["heal"] = 0
    if role != "ranged":
        w["rap"] = 0
    w["spellcrit"] = w.get("crit", 0) if role in ("caster", "healer") else w.get("crit", 0) * 0.25 if w.get("sp") else 0
    w.setdefault("weapondmg", w.get("weapon_mh", 0) * 0.5)
    if key not in DUAL:
        aim = G.HIT_TARGET.get(role, 0)
        w["hit"] = w.get("hit", 0) * 0.5 * ((aim - race_hit) / aim if aim else 1)
    return w


def value(w, stats, only=None, crit=True):
    total = 0.0
    for stat, amount in stats.items():
        if stat == "crit":
            total += w.get("crit", 0) * amount if crit else 0
        elif only is None or stat in only:
            total += w.get(stat, 0) * amount
    return total


def written(key, cls, role, slot):
    """The written orders, for the slots a number cannot rank ; [] : not a slot for this spec."""
    bear, feral = key == "feral-tank-druid", cls == 11 and key.startswith("feral")
    mana = cls in G.MANA_CLASSES and not bear
    if slot == "CHILI":
        return ([12217, 9088] if role == "tank" else [12217]) if role in ("melee", "tank") else []
    if slot == "HEALTHPOT":
        return [241650, 18253, 13446, 3928]
    if slot == "MANAPOT":
        return [13444, 18253, 13443, 6149] if mana else []
    if slot == "RUNE":
        if cls == 4:
            return [7676, 9421, 11951, 11952]
        if feral and not bear:
            return [7676, 20520, 12662, 9421, 11951]
        if role == "tank" or not mana:
            return [9421, 11951] + ([20520, 12662] if mana else [11952])
        return ([8008] if cls == 8 else []) + [20520, 12662, 9421, 11952, 11951]
    if slot == "GUARD":
        return [13457, 13458, 13459, 13456, 13461, 9036, 5634, 20008, 3387]
    if slot == "BOMB":
        return [10646, 260817, 18641, 260814, 15993] if role in ("melee", "tank") else [260817, 18641, 260814, 15993, 10646]
    return []


def usable(game, cls, item):
    mask = int(game.sparse[item]["AllowableClass"])
    return mask < 0 or bool(mask & (1 << (cls - 1)))


def rank(game, stats_of, key, cls, role, weights, first=(), race_hit=0.0):
    """{slot: [(item, score or None)]}, best first, and the elixir slot whose critical strike counts."""
    w = weigh(weights, role, key, race_hit)
    out, carrier = {}, None

    def order(items, only=None, crit=True):
        rows = [(item, value(w, stats_of[item], only, crit)) for item in items if usable(game, cls, item)]
        # as good in this slot : Method.gg's first choice, then the one that brings more besides, then the written order
        return sorted((r for r in rows if r[1] > 0), key=lambda r: (-round(r[1], 6), r[0] not in first, -value(w, stats_of[r[0]], None, False), items.index(r[0])))

    # An elixir has a slot when its stat is worth something to the spec : critical strike alone, which any of them
    # carries, does not open one unless no other does.
    stat_slots = [s for s in SLOTS if s[0] in ELIXIR_STATS]
    worth = {s[0]: order(s[5], s[4], False) for s in stat_slots}
    live = [s for s in stat_slots if worth[s[0]] and worth[s[0]][0][1] >= 1]
    totals = []
    for index, chosen in enumerate(live):
        total = sum(order(s[5], s[4], s is chosen)[0][1] for s in live)
        totals.append((-round(total, 6), index, chosen[0]))
    carrier = min(totals)[2] if totals else None
    for slot, _, _, _, only, items in SLOTS:
        if only == "order":
            rows = [(item, None) for item in written(key, cls, role, slot) if usable(game, cls, item)]
        elif slot == "WEAPON":
            if cls == 4:
                rows = [(item, None) for item in (8928, 20844, 10918, 8927, 8985)]
            elif key in ("enhancement-shaman", "beast-mastery-hunter", "marksmanship-hunter"):
                rows = []       # a shaman's own weapon spells take the place ; a hunter shoots
            elif role in ("caster", "healer"):
                rows = order(OILS)
            else:
                rows = order(STONES + (OILS[:2] if w["spelldmg"] else []))
                rows += [(item, None) for item in ON_HIT]
        elif slot in ELIXIR_STATS:
            rows = order(items, only, slot == carrier) if any(s[0] == slot for s in live) else []
        else:
            rows = order(items, only, only is None)
            if slot == "FOOD" and rows:
                best = {item: value(w, stats_of[item]) for item in UNSURE}
                rows += [(item, None) for item in sorted(UNSURE, key=lambda i: -best[i]) if best[item] > rows[0][1]]
        if rows:
            top = rows[0][1]
            out[slot] = [(item, None if v is None else max(1, int(100 * v / top + 0.5))) for item, v in rows]
    return out, carrier


def read_method():
    out = {}
    with open(METHOD, encoding="utf-8") as handle:
        for line in handle:
            if line.startswith("#") or not line.strip():
                continue
            key, date, first, other = [part.strip() for part in line.split("|")]
            out[key] = (date, [int(x) for x in first.split(",") if x], [int(x) for x in other.split(",") if x])
    return out


def packed(rows):
    return ",".join("%d" % item if points is None else "%d:%d" % (item, points) for item, points in rows)


def build():
    game = G.Game()
    where = G.sources(game, G.atlasloot_root())[0]
    races, method = G.racials(game), read_method()
    items = {i for s in SLOTS if s[5] for i in s[5]} | set(OILS + STONES + ON_HIT + UNSURE)
    for key, cls, _, role, _, _ in G.SPECS:
        for slot in SLOTS:
            items.update(written(key, cls, role, slot[0]))
    items.update((8928, 20844, 10918, 8927, 8985))
    missing = [i for i in items if i not in game.sparse]
    if missing:
        raise SystemExit("not in this build: %s" % sorted(missing))
    stats_of = {item: effects(game, item) for item in items}
    out = ["-- Dawnwatch: the Consumables page's data. Written by tools\\dawnwatch_consumables.py: do not edit by hand, run the tool again.",
           "-- Effects: the game's own tables (build 1.60.1.%d, with WoW Forever's hotfixes). Who makes an item: AtlasLoot's lists" % G.BUILD,
           "-- (GPL v2), read as data. Marks: which items Method.gg's WoW Forever consumables pages name. Order: Dawnwatch's own weights.",
           "local ADDON, ns = ...", "", "DawnwatchData = DawnwatchData or {}", "DawnwatchData.CONSUMABLES = {",
           '\tBUILD = "1.60.1.%d",' % G.BUILD, '\tMADE = "%s",' % MADE,
           "\tGROUPS = { %s }," % ", ".join(G.lua_text(g) for g in GROUPS), "\tSLOTS = {"]
    for slot, group, label, about, _, _ in SLOTS:
        out.append("\t\t{ key = %s, group = %s, label = %s, about = %s }," % tuple(G.lua_text(x) for x in (slot, group, label, about)))
    out += ["\t},", "\t-- { what it gives, where it comes from, 1 : not confirmed to be in the game }", "\tITEMS = {"]
    for item in sorted(items):
        source = SOURCE.get(item)
        if not source:
            texts = [text for _, text in where.get(item, [])]
            source = "; ".join(dict.fromkeys(texts[:2])) or "Where from is not known yet"
        out.append("\t\t[%d] = { %s, %s%s }, -- %s" % (item, G.lua_text(words(stats_of[item], item)), G.lua_text(source),
                                                    ", 1" if item in UNSURE else "", game.name(item)))
    out += ["\t},", "\t-- slots : \"item:score,item\", best first ; races : the slots whose list is another one for that race",
            "\tSPECS = {"]
    for key, cls, _, role, weights, _ in G.SPECS:
        date, first, other = method.get(key, ("", [], []))
        base, carrier = rank(game, stats_of, key, cls, role, weights, first)
        known = lambda ids: ", ".join("[%d] = true" % i for i in sorted(ids) if i in items)  # noqa: E731
        out.append("\t\t[%s] = {" % G.lua_text(key))
        out.append("\t\t\tcrit = %s, method = %s," % (G.lua_text(carrier or ""), G.lua_text(date)))
        out.append("\t\t\tpicks = { %s }," % known(first))
        out.append("\t\t\tnamed = { %s }," % known(other))
        out.append("\t\t\tslots = {")
        for slot in SLOTS:
            if slot[0] in base:
                out.append("\t\t\t\t%s = %s," % (slot[0], G.lua_text(packed(base[slot[0]]))))
        out.append("\t\t\t},")
        out.append("\t\t\traces = {")
        for race, racial in races.items():
            if cls not in racial["classes"]:
                continue
            own, own_carrier = rank(game, stats_of, key, cls, role, G.race_weights(weights, racial, cls), first,
                                    racial["hit"]["spell" if role in ("caster", "healer") else "attack"])
            changed = ["%s = %s" % (s[0], G.lua_text(packed(own.get(s[0], [])))) for s in SLOTS if own.get(s[0]) != base.get(s[0])]
            if own_carrier != carrier:
                changed.append("crit = %s" % G.lua_text(own_carrier or ""))
            if changed:
                out.append("\t\t\t\t[%d] = { %s }," % (race, ", ".join(changed)))
        out += ["\t\t\t},", "\t\t},"]
    out += ["\t},", "}", ""]
    return "\n".join(out)


def main():
    text = build()
    if "--check" in sys.argv:
        with open(OUT, encoding="utf-8", newline="") as handle:
            same = handle.read() == text
        print("Consumables.lua is " + ("what the tool writes" if same else "NOT what the tool would write"))
        return 0 if same else 1
    with open(OUT, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)
    print("wrote %s (%d bytes)" % (OUT, len(text.encode("utf-8"))))
    return 0


if __name__ == "__main__":
    sys.exit(main())
