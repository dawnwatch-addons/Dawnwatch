"""Dawnwatch 0.26.0 : the gear data for the Gear Guide, and a report to read it by. Since 0.33.0 (the user, 2026-12-11:
"since the raids are out now, we want to have a 'bis' (from the new bosses (confirmed loot)) and then pre-bis";
"horde only items should not show for alliance characters, vice versa"; "take into account character racials too")
also: WoW Forever's raids (The Barrow Deeps, Hyjal Summit, Onyxia's Lair) and tier 1, each item's faction, each race's
racials, and the picks Dawnwatch's score makes for each race (hit counted up to the guide's target).

Writes
  addons\\Dawnwatch_Data\\GearGuide.lua    ns.Data.GEARGUIDE: specs, items (slot, item level, quality, where from),
                                          per spec and slot the guide's picks and the next best by score, sets;
                                          read by the Gear Guide page (0.27.0 ; until then it was kept in
                                          tools\\data\\gear-guides\\, out of the addon)
  docs\\dawnwatch-gear-data.md            the report: sources, checks, stat weights, each spec's picks and top five
  docs\\dawnwatch-gear-lists.md           each spec's full lists: the guide's picks, then the top ten by score

From
  tools\\data\\wowf-<build>\\*.csv          this build's own tables, as wago.tools serves them
  tools\\data\\wowf-<build>\\hotfix\\*.csv   the rows WoW Forever's server sent on top (tools\\dawnwatch_hotfix.py):
                                          about 8,500 reworked or new items are only there
  tools\\data\\gear-guides\\method-wowf.txt Method.gg's WoW Forever pre-raid lists (item numbers, credited)
  tools\\data\\gear-guides\\wowhead-tooltips.txt  what Wowhead's WoW Forever tooltips show for 27 items and 11 set
                                          bonuses: the tool works them out and stops on any difference not marked known
  tools\\data\\gear-guides\\raid-loot-forever.txt  raid loot AtlasLoot does not list with that boss, where wowtbc.gg's
                                          and Method.gg's WoW Forever loot tables agree (since 2026-12-16)
  AtlasLoot (installed in the client, GPL v2): where an item comes from, read as data and credited; nothing of it is
                                          copied into Dawnwatch but the facts (instance, boss, faction, profession).
                                          Its lists choose WoW Forever's content as they load, so they are run as the
                                          game runs them for Forever, in a closed Lua 5.1 (lupa): see ATLASLOOT_HARNESS

How an item's numbers are worked out (each checked against Wowhead's WoW Forever tooltips: see the report):
  stats       ItemSparse StatModifier_bonusStat_N with StatPercentEditor_N: amount = floor(pct x budget / 10000 + 0.5),
              budget = RandPropPoints[item level], the column of its quality (Epic, Superior, Good) and of its slot
              (0 head, chest, legs, two-hand; 1 shoulder, waist, feet, hands, trinket; 2 neck, wrist, finger, back,
              shield, held in off hand; 3 one-hand weapons; 4 ranged weapons, relics)
  armour      ItemArmorTotal[level][material] x ArmorLocation[slot] x ItemArmorQuality[level][quality]; shields
              ItemArmorShield[level][quality]
  damage      ItemDamage<kind>[level][quality] = DPS; x 2/3 for a one-hand caster weapon, x 0.7425 for a two-hand one
              (ItemSparse Flags_4 bit 0x100); average = DPS x speed; low = floor(avg x (1 - variance/2)), high =
              floor(avg x (1 + variance/2) + 0.5)
  caster weapons  Flags_4 bit 0x200: spell damage and healing = 2 x budget (column 0); bit 0x400: healing =
              round(3.75 x budget), damage = a third of it
  equip effects   ItemXItemEffect -> ItemEffect (trigger 1, on equip) -> SpellEffect (apply aura): attack power,
              crit, hit, spell damage, healing, mana per 5, resistances; procs and use effects are marked, not scored;
              an equip spell with no text is a helper the tooltip does not print (a bonus in some zones): situational
  spell texts (set bonuses)  the game's variables filled in: $s1 (a range where the effect has a variance), $d, $h,
              $u, $n, $o, $t, $proccooldown, $/1000;s1, ${...} with its decimals; any left over gives the spell's name

Usage:  tools\\.venv\\Scripts\\python.exe -I tools\\dawnwatch_gear.py [--check]     (lupa is in that venv: .\\wf.ps1 setup)
        --check : write nothing; say whether the three files are what this would write (exit 1 if not)
Run tools\\dawnwatch_hotfix.py first after the client updates (or the server sends new hotfixes).
"""
import collections
import csv
import io
import math
import os
import re
import sys
import types

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = 71427
DATA = os.path.join(ROOT, "tools", "data", "wowf-%d" % BUILD)
GUIDES = os.path.join(ROOT, "tools", "data", "gear-guides", "method-wowf.txt")
TOOLTIPS = os.path.join(ROOT, "tools", "data", "gear-guides", "wowhead-tooltips.txt")
WOWHEAD = os.path.join(ROOT, "tools", "data", "gear-guides", "wowhead-wowf.txt")
RAID_LOOT = os.path.join(ROOT, "tools", "data", "gear-guides", "raid-loot-forever.txt")
WOWHEAD_RAID = os.path.join(ROOT, "tools", "data", "gear-guides", "wowhead-raid-wowf.txt")
OUT_LUA = os.path.join(ROOT, "addons", "Dawnwatch_Data", "GearGuide.lua")
OUT_DOC = os.path.join(ROOT, "docs", "dawnwatch-gear-data.md")
OUT_LISTS = os.path.join(ROOT, "docs", "dawnwatch-gear-lists.md")
MADE = "2026-12-16"
TOP = 10            # the next best under the guide's pick, pre-raid
RAID_TOP = 5        # the next best under a raid pick (the user, 2026-12-03: "bis, top 5 below bis")
PICK_CANDIDATES = 40   # per slot, the best by score a race's picks choose from
REPORT_TOP = 5      # in the main report
PVP_TOP = 5         # PvP rewards, a list of their own
RANKED_KEEP = 30    # kept per slot, guides' picks included: the page shows the 10 best the chosen guide does not list

# ---------------------------------------------------------------------------------------------------------------
# The game's tables: the build's own rows, with the server's hotfixes on top
# ---------------------------------------------------------------------------------------------------------------

BASE_IDS = {}


def table(name):
    rows = {}
    with open(os.path.join(DATA, name + ".csv"), encoding="utf-8", newline="") as handle:
        for row in csv.DictReader(handle):
            rows[int(row["ID"])] = row
    BASE_IDS[name] = set(rows)
    hot = os.path.join(DATA, "hotfix", name + ".csv")
    hotfixed = set()
    if os.path.exists(hot):
        with open(hot, encoding="utf-8", newline="") as handle:
            for row in csv.DictReader(handle):
                key = int(row["ID"])
                if row["HotfixStatus"] == "valid":
                    rows[key] = row
                    hotfixed.add(key)
                else:
                    rows.pop(key, None)
    return rows, hotfixed


def by_level(rows, column="ItemLevel"):
    return {int(row[column]): row for row in rows.values()}


# ---------------------------------------------------------------------------------------------------------------
# Classes, slots, stats
# ---------------------------------------------------------------------------------------------------------------

CLASSES = {1: "WARRIOR", 2: "PALADIN", 3: "HUNTER", 4: "ROGUE", 5: "PRIEST", 7: "SHAMAN", 8: "MAGE", 9: "WARLOCK", 11: "DRUID"}
CLASS_NAMES = {1: "Warrior", 2: "Paladin", 3: "Hunter", 4: "Rogue", 5: "Priest", 7: "Shaman", 8: "Mage", 9: "Warlock", 11: "Druid"}
# armour subclasses each class wears at 60 (0 misc, 1 cloth, 2 leather, 3 mail, 4 plate, 6 shield, 7 libram, 8 idol,
# 9 totem); weapon subclasses (0/1 axe, 2 bow, 3 gun, 4/5 mace, 6 polearm, 7/8 sword, 10 staff, 13 fist, 15 dagger,
# 16 thrown, 18 crossbow, 19 wand). Classic's tables, with what WoW Forever's guides show beyond them: rogues use
# one-hand axes (Flurry Axe), druids polearms (Tuskblade Halberd).
ARMOUR = {1: {0, 1, 2, 3, 4, 6}, 2: {0, 1, 2, 3, 4, 6, 7}, 3: {0, 1, 2, 3}, 4: {0, 1, 2}, 5: {0, 1}, 7: {0, 1, 2, 3, 6, 9},
          8: {0, 1}, 9: {0, 1}, 11: {0, 1, 2, 8}}
WEAPONS = {1: {0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18}, 2: {0, 1, 4, 5, 6, 7, 8},
           3: {0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 18}, 4: {0, 2, 3, 4, 7, 13, 15, 16, 18}, 5: {4, 10, 15, 19},
           7: {0, 1, 4, 5, 10, 13, 15}, 8: {7, 10, 15, 19}, 9: {7, 10, 15, 19}, 11: {4, 5, 6, 10, 13, 15}}
DUAL_WIELD = {1, 3, 4}

INV_SLOT = {1: "HEAD", 2: "NECK", 3: "SHOULDER", 5: "CHEST", 20: "CHEST", 6: "WAIST", 7: "LEGS", 8: "FEET", 9: "WRIST",
            10: "HANDS", 11: "FINGER", 12: "TRINKET", 16: "BACK", 13: "ONEHAND", 21: "MAINHAND", 22: "OFFHAND",
            14: "OFFHAND", 23: "OFFHAND", 17: "TWOHAND", 15: "RANGED", 25: "RANGED", 26: "RANGED", 28: "RANGED"}
SLOTS = ["HEAD", "NECK", "SHOULDER", "BACK", "CHEST", "WRIST", "HANDS", "WAIST", "LEGS", "FEET", "FINGER", "TRINKET",
         "MAINHAND", "OFFHAND", "TWOHAND", "RANGED"]
SLOT_NAMES = {"HEAD": "Head", "NECK": "Neck", "SHOULDER": "Shoulder", "BACK": "Back", "CHEST": "Chest", "WRIST": "Wrist",
              "HANDS": "Hands", "WAIST": "Waist", "LEGS": "Legs", "FEET": "Feet", "FINGER": "Finger", "TRINKET": "Trinket",
              "MAINHAND": "Main hand", "OFFHAND": "Off hand", "TWOHAND": "Two-hand", "RANGED": "Ranged or relic"}
# a guide's slot words, to its page slot (weapons go by the item's own kind)
GUIDE_SLOT = [("helm", "HEAD"), ("head", "HEAD"), ("neck", "NECK"), ("shoulder", "SHOULDER"), ("cloak", "BACK"),
              ("back", "BACK"), ("chest", "CHEST"), ("wrist", "WRIST"), ("bracer", "WRIST"), ("hand", "HANDS"),
              ("glove", "HANDS"), ("waist", "WAIST"), ("belt", "WAIST"), ("leg", "LEGS"), ("feet", "FEET"),
              ("boot", "FEET"), ("ring", "FINGER"), ("finger", "FINGER"), ("trinket", "TRINKET")]

# ItemSparse StatModifier_bonusStat numbers, as this build's tooltips name them (checked against Wowhead's WoW
# Forever tooltips: see the report)
STAT_NAMES = {0: "mana", 1: "health", 3: "agi", 4: "str", 5: "int", 6: "spi", 7: "sta", 12: "def", 13: "dodge_r",
              14: "parry_r", 15: "block_r", 31: "hit_r", 32: "crit_r", 36: "haste_r", 37: "exp_r", 38: "ap", 39: "rap",
              41: "heal", 42: "spelldmg", 43: "mp5", 45: "sp", 46: "hp5", 47: "pen", 48: "blockvalue", 50: "bonusarmor",
              51: "res", 52: "res", 53: "res", 54: "res", 55: "res", 56: "res", 83: "weapondmg", 84: "holy",
              85: "fire", 86: "nature", 87: "frost", 88: "shadow", 89: "arcane", 124: "allres"}
SKILL_STATS = set(range(90, 112))           # "Increased Axes +1" and the like: weapon skills
SITUATIONAL = set(range(112, 124)) | set(range(125, 140))   # gathering skills; slaying (attack power against a kind)
RATING = {"crit_r": ("crit", 14), "hit_r": ("hit", 10), "haste_r": ("haste", 10), "exp_r": ("exp", 10),
          "dodge_r": ("dodge", 12), "parry_r": ("parry", 15), "block_r": ("block", 5)}
SCHOOLS = {2: "holy", 4: "fire", 8: "nature", 16: "frost", 32: "shadow", 64: "arcane"}

# ---------------------------------------------------------------------------------------------------------------
# Races, factions, hit (0.33.0). WoW Forever's races (ChrRaces; CharBaseInfo says which race may be which class) and
# their racials (each race's skill line in SkillLineAbility; passive spells only), from the game's own tables.
# ---------------------------------------------------------------------------------------------------------------

PLAYABLE = (1, 3, 4, 7, 95, 2, 5, 6, 8, 96)   # WoW Forever's races: Human, Dwarf, Night Elf, Gnome, Skyborne (High Order);
                                              # Orc, Undead, Tauren, Troll, Skyborne (Windshaper)
RACE_SKILL = {1: 754, 2: 125, 3: 101, 4: 126, 5: 220, 6: 124, 7: 753, 8: 733, 95: 2980, 96: 2980}
MANA_CLASSES = {2, 3, 5, 7, 8, 9, 11}
STAT_INDEX = {0: "str", 1: "agi", 2: "sta", 3: "int", 4: "spi"}
# The hit a spec's picks aim for from gear, in percent: Method.gg's guides ("Hit until 8%", "Hit to 17%"); healers none.
# Past it, hit counts for nothing when the picks are made. Hit from talents is not known here and not counted.
HIT_TARGET = {"melee": 8, "ranged": 8, "tank": 8, "caster": 17}

# ---------------------------------------------------------------------------------------------------------------
# Specs: Method's 27 WoW Forever guides; Dawnwatch's own weights (per point; crit, hit, haste, expertise, dodge,
# parry and block per 1%). Melee in attack power, casters in spell damage, healers in healing, tanks in their own
# points. Hit is weighted as below its cap: the ranking does not stop counting it at the cap.
# ---------------------------------------------------------------------------------------------------------------

def W(**kw):
    return kw

MELEE_WARRIOR = W(str=2.0, agi=1.6, ap=1.0, crit=25, hit=24, haste=18, exp=22, sta=0.1, weapon_mh=12, weapon_oh=6, weapon_2h=13, skill=3, weapondmg=4)
SPECS = [
    # key, class, name, role, weights, reason
    ("arms-warrior", 1, "Arms", "melee", MELEE_WARRIOR,
     "Strength is two attack power for a warrior; agility one, plus crit. Hit until 8% (Method), then crit, haste. Two-hand damage counts a lot."),
    ("fury-warrior", 1, "Fury", "melee", MELEE_WARRIOR,
     "As Arms; both weapons' damage counts, the off hand half."),
    ("protection-warrior", 1, "Protection", "tank",
     W(sta=1.0, armor=0.05, bonusarmor=0.07, def_=1.0, dodge=12, parry=10, block=6, blockvalue=0.25, hit=8, exp=10, str=0.4, agi=0.5, ap=0.15, crit=3, weapon_mh=1.0, res=0.05, allres=0.2),
     "Method: stamina, expertise to 6.5%, hit to 8%, defense to 440, armour, then the rest."),
    ("holy-paladin", 2, "Holy", "healer",
     W(heal=1.0, sp=1.0, int=0.7, crit=14, mp5=1.4, spi=0.2, haste=6, sta=0.05),
     "Method: healing, intellect, crit, mana per 5, spirit."),
    ("protection-paladin", 2, "Protection", "tank",
     W(sta=1.0, def_=1.2, armor=0.05, bonusarmor=0.07, hit=9, exp=9, sp=0.35, holy=0.3, block=6, blockvalue=0.3, dodge=10, parry=8, crit=3, str=0.3, agi=0.4, int=0.1, weapon_mh=1.0, res=0.05, allres=0.2),
     "Method: defense, stamina, hit, expertise, spell power (holy threat), block."),
    ("retribution-paladin", 2, "Retribution", "melee",
     W(str=2.0, agi=1.2, ap=1.0, crit=20, hit=24, exp=22, haste=14, sp=0.7, holy=0.5, int=0.3, sta=0.1, weapon_2h=13, weapon_mh=10, skill=3, weapondmg=4),
     "Method: hit, expertise, spell power, strength and attack power, intellect, crit."),
    ("beast-mastery-hunter", 3, "Beast Mastery", "ranged",
     W(rap=1.0, agi=2.0, int=1.4, str=0.5, ap=0.3, crit=22, hit=24, haste=14, sta=0.1, mp5=0.5, weapon_r=10, skill=2),
     "Method: agility = intellect > strength with Careful Aim. Ranged weapon damage counts; melee weapons for their stats only."),
    ("marksmanship-hunter", 3, "Marksmanship", "ranged",
     W(rap=1.0, agi=2.0, int=1.4, str=0.5, ap=0.3, crit=24, hit=24, haste=14, sta=0.1, mp5=0.5, weapon_r=11, skill=2),
     "As Beast Mastery, crit a little higher."),
    ("survival-hunter", 3, "Survival", "ranged",
     W(rap=0.8, ap=0.6, agi=2.0, int=1.2, str=0.8, crit=22, hit=24, haste=14, exp=12, sta=0.1, mp5=0.4, weapon_r=7, weapon_mh=6, weapon_oh=3, skill=2),
     "Method's Survival list dual-wields (Teebu's Blazing Longsword, Distracting Dagger): melee damage and attack power count too."),
    ("assassination-rogue", 4, "Assassination", "melee",
     W(agi=2.0, str=1.0, ap=1.0, crit=24, hit=26, exp=22, haste=18, sta=0.1, weapon_mh=12, weapon_oh=6, skill=3, weapondmg=4),
     "Method: weapon damage, hit and expertise, agility, crit, strength. Agility is attack power and crit for a rogue."),
    ("combat-rogue", 4, "Combat", "melee",
     W(agi=2.0, str=1.0, ap=1.0, crit=22, hit=26, exp=24, haste=20, sta=0.1, weapon_mh=13, weapon_oh=7, skill=4, weapondmg=4),
     "As Assassination; weapon damage and skill a little higher."),
    ("subtlety-rogue", 4, "Subtlety", "melee",
     W(agi=2.0, str=1.0, ap=1.0, crit=24, hit=26, exp=22, haste=18, sta=0.1, weapon_mh=12, weapon_oh=6, skill=3, weapondmg=4),
     "As Assassination."),
    ("holy-priest", 5, "Holy", "healer",
     W(heal=1.0, sp=1.0, spi=0.9, mp5=1.3, int=0.6, sta=0.1, crit=8, haste=6),
     "Method: healing >= spirit > mana per 5 > intellect > stamina > crit."),
    ("discipline-priest", 5, "Discipline", "healer",
     W(heal=1.0, sp=1.0, spi=0.9, mp5=1.3, int=0.6, sta=0.1, crit=8, haste=6),
     "Wowhead's guide only (Method has no Discipline guide); Holy's weights."),
    ("shadow-priest", 5, "Shadow", "caster",
     W(sp=1.0, spelldmg=1.0, shadow=1.0, hit=14, crit=8, int=0.35, spi=0.25, haste=9, pen=0.6, mp5=0.5, sta=0.05),
     "Method: hit to cap, spell damage, crit, intellect, spirit. Shadow damage counts as spell damage."),
    ("elemental-shaman", 7, "Elemental", "caster",
     W(sp=1.0, spelldmg=1.0, nature=1.0, fire=0.3, frost=0.2, hit=14, haste=11, crit=9, int=0.4, mp5=0.7, spi=0.1, pen=0.4, sta=0.05),
     "Method: hit, spell power, haste, crit, intellect, mana per 5. Lightning is nature damage."),
    ("enhancement-shaman", 7, "Enhancement", "melee",
     W(str=2.0, agi=1.3, ap=1.0, int=0.8, crit=20, hit=24, exp=20, haste=14, sp=0.3, mp5=0.6, spi=0.2, sta=0.1, weapon_2h=13, weapon_mh=10, skill=3, weapondmg=4),
     "Method: hit, strength, intellect, crit and agility, spirit and mana per 5. A two-hand weapon (The Unstoppable Force)."),
    ("restoration-shaman", 7, "Restoration", "healer",
     W(heal=1.0, sp=1.0, crit=12, int=0.7, mp5=1.4, spi=0.2, haste=6, sta=0.05),
     "Method: healing, crit, intellect, mana per 5, spirit."),
    ("arcane-mage", 8, "Arcane", "caster",
     W(sp=1.0, spelldmg=1.0, arcane=1.0, hit=14, crit=10, pen=0.6, haste=9, int=0.45, spi=0.2, mp5=0.5, sta=0.05),
     "Method: hit, spell damage, crit, spell piercing, haste, intellect, spirit."),
    ("fire-mage", 8, "Fire", "caster",
     W(sp=1.0, spelldmg=1.0, fire=1.0, hit=14, crit=11, haste=9, pen=0.5, int=0.35, spi=0.15, mp5=0.4, sta=0.05),
     "Method: hit, spell damage, crit, haste, spell piercing, intellect, spirit."),
    ("frost-mage", 8, "Frost", "caster",
     W(sp=1.0, spelldmg=1.0, frost=1.0, hit=14, crit=10, haste=9, int=0.4, pen=0.4, spi=0.15, mp5=0.4, sta=0.05),
     "Method: hit, spell damage, crit, haste, intellect, spell piercing, spirit."),
    ("affliction-warlock", 9, "Affliction", "caster",
     W(sp=1.0, spelldmg=1.0, shadow=1.0, hit=14, pen=0.6, crit=7, int=0.3, haste=8, mp5=0.4, spi=0.1, sta=0.1),
     "Method: hit to 17%, spell damage, shadow damage, spell piercing, crit, intellect, haste."),
    ("demonology-warlock", 9, "Demonology", "caster",
     W(sp=1.0, spelldmg=1.0, shadow=0.8, fire=0.6, hit=14, pen=0.5, crit=8, haste=8, int=0.3, mp5=0.4, spi=0.1, sta=0.1),
     "Method: hit to 17%, spell damage, fire and shadow damage, spell piercing, crit, haste."),
    ("destruction-warlock", 9, "Destruction", "caster",
     W(sp=1.0, spelldmg=1.0, fire=0.8, shadow=0.7, hit=14, pen=0.7, haste=9, crit=9, int=0.3, mp5=0.4, spi=0.1, sta=0.1),
     "Method: hit to 17%, spell piercing, spell damage, haste, fire damage, shadow damage, crit."),
    ("balance-druid", 11, "Balance", "caster",
     W(sp=1.0, spelldmg=1.0, arcane=0.6, nature=0.6, pen=0.8, hit=14, haste=11, crit=9, int=0.35, mp5=0.4, spi=0.1, sta=0.05),
     "Method: spell piercing, hit to 17%, haste, spell damage, crit, arcane and nature damage, intellect."),
    ("feral-dps-druid", 11, "Feral (cat)", "melee",
     W(str=2.0, agi=2.2, ap=1.0, feralap=1.0, crit=25, hit=24, exp=22, haste=16, sta=0.1, weapon_2h=13, weapon_mh=13, skill=2, weapondmg=4),
     "Method: paw damage is the weapon's DPS x 1 in WoW Forever; strength 2 attack power, agility 1 attack power and 1% crit per 20."),
    ("feral-tank-druid", 11, "Feral (bear)", "tank",
     W(str=0.42, agi=0.34, sta=1.02, ap=0.19, feralap=0.19, hit=7.66, crit=4.58, haste=2.83, exp=14.91, skill=2.18, weapon_2h=2.68, weapon_mh=2.68, weapondmg=1.19, armor=0.20, bonusarmor=0.20, def_=0.45, dodge=-0.07, health=0.08),
     "Method's own stat weights for bear (EP), used as they are."),
    ("restoration-druid", 11, "Restoration", "healer",
     W(heal=1.0, sp=1.0, int=0.65, spi=0.6, mp5=1.3, crit=8, haste=6, sta=0.05),
     "Method: healing, intellect, spirit, mana per 5, crit, haste."),
]

ROLE_NAMES = {"melee": "melee damage", "ranged": "ranged damage", "caster": "spell damage", "healer": "healing", "tank": "tank"}

# ---------------------------------------------------------------------------------------------------------------
# Items
# ---------------------------------------------------------------------------------------------------------------

class Game:
    def __init__(self):
        self.sparse, self.hotfixed = table("ItemSparse")
        self.item, _ = table("Item")
        self.rpp = table("RandPropPoints")[0]
        self.armor_quality = table("ItemArmorQuality")[0]
        self.armor_total = by_level(table("ItemArmorTotal")[0])
        self.armor_location = table("ArmorLocation")[0]
        self.armor_shield = by_level(table("ItemArmorShield")[0])
        self.damage = {name: by_level(table(name)[0]) for name in (
            "ItemDamageOneHand", "ItemDamageTwoHand", "ItemDamageRanged", "ItemDamageThrown", "ItemDamageWand")}
        self.item_effect = table("ItemEffect")[0]
        self.links = collections.defaultdict(list)
        for row in table("ItemXItemEffect")[0].values():
            self.links[int(row["ItemID"])].append(int(row["ItemEffectID"]))
        self.spell_effects = collections.defaultdict(list)
        for row in table("SpellEffect")[0].values():
            self.spell_effects[int(row["SpellID"])].append(row)
        self.spell_names = {key: row["Name_lang"] for key, row in table("SpellName")[0].items()}
        self.spells = table("Spell")[0]
        self.spell_misc = {int(r["SpellID"]): r for r in table("SpellMisc")[0].values() if r["DifficultyID"] == "0"}
        self.aura_options = {int(r["SpellID"]): r for r in table("SpellAuraOptions")[0].values() if r["DifficultyID"] == "0"}
        self.durations = table("SpellDuration")[0]
        self.unresolved_texts = 0
        self.item_sets = table("ItemSet")[0]
        # equip limits shared by several items ("Watcher's Ring": one of The Watchers' signets at a time; "Artisan's
        # Tier": one crafted tier piece): {category: how many may be worn}; a build read before 0.39.2 has no table
        path = os.path.join(DATA, "ItemLimitCategory.csv")
        self.equip_limits = {key: int(row["Quantity"]) for key, row in table("ItemLimitCategory")[0].items()
                             if int(row["Flags"]) & 1} if os.path.exists(path) else {}
        self.set_spells = collections.defaultdict(list)
        for row in table("ItemSetSpell")[0].values():
            self.set_spells[int(row["ItemSetID"])].append((int(row["Threshold"]), int(row["SpellID"])))
        self.unknown_stats = collections.Counter()
        self.unknown_auras = collections.Counter()
        self.races = table("ChrRaces")[0]
        self.factions = table("Faction")[0]
        self.race_classes = collections.defaultdict(set)
        for row in table("CharBaseInfo")[0].values():
            self.race_classes[int(row["RaceID"])].add(int(row["ClassID"]))
        self.skill_spells = collections.defaultdict(list)       # skill line -> [(spell, race mask or 0)]
        for row in table("SkillLineAbility")[0].values():
            mask = (int(row["RaceMasks_0"]) & 0xFFFFFFFF) | ((int(row["RaceMasks_1"]) & 0xFFFFFFFF) << 32)
            self.skill_spells[int(row["SkillLine"])].append((int(row["Spell"]), mask))

    def side_of_race(self, race):
        return "Horde" if self.races[race]["Alliance"] == "1" else "Alliance"

    def race_bit(self, race):
        return 1 << int(self.races[race]["PlayableRaceBit"])

    def faction(self, item):
        """"Alliance" or "Horde" when the game lets only that side have the item: its flags (Horde 0x1, Alliance 0x2 in
        the second flag word), the reputation it asks for (one under the Alliance's or the Horde's forces: Theramore
        Expeditionary Force, Darkspear Raiders, battlegrounds) or the races it allows; None for both."""
        row = self.sparse[item]
        flags = int(row["Flags_1"])
        if flags & 0x1 and not flags & 0x2:
            return "Horde"
        if flags & 0x2 and not flags & 0x1:
            return "Alliance"
        faction, seen = int(row["MinFactionID"] or 0), set()
        while faction and faction not in seen and faction in self.factions:
            seen.add(faction)
            if faction in (469, 891):
                return "Alliance"
            if faction in (67, 892):
                return "Horde"
            faction = int(self.factions[faction]["ParentFactionID"] or 0)
        mask = (int(row["AllowableRace_0"]) & 0xFFFFFFFF) | ((int(row["AllowableRace_1"]) & 0xFFFFFFFF) << 32)
        if mask in (0, 0xFFFFFFFFFFFFFFFF):
            return None
        sides = {self.side_of_race(race) for race in PLAYABLE if mask & self.race_bit(race)}
        return sides.pop() if len(sides) == 1 else None

    def before_raids(self):
        if not hasattr(self, "_before"):
            self._before = set()
            for name in ("ItemSparse.csv", os.path.join("hotfix", "ItemSparse.csv")):
                path = os.path.join(ROOT, "tools", "data", "wowf-%d" % BEFORE_RAIDS, name)
                with io.open(path, encoding="utf-8", newline="") as handle:
                    self._before.update(int(row["ID"]) for row in csv.DictReader(handle))
        return self._before

    def twin(self, item):
        """The other faction's version of an item (the game's own link between them), or 0."""
        return int(self.sparse[item]["OppositeFactionItemID"] or 0)

    def limit_of(self, item):
        """(equip limit category, how many of it may be worn) for an item, (0, 0) for none."""
        row = self.sparse.get(item)
        category = int(row["LimitCategory"] or 0) if row else 0
        return (category, self.equip_limits[category]) if category in self.equip_limits else (0, 0)

    def name(self, item):
        return self.sparse[item]["Display_lang"]

    def random(self, item):
        """An item whose stats come from a random enchantment ("Master's Hat of Shadow Wrath"): uncommon or better
        armour or a weapon with no stats and no effects of its own. This build's tables do not say which; the server
        gives each copy its suffix."""
        row = self.sparse[item]
        if int(row["OverallQualityID"]) not in (2, 3, 4) or self.item[item]["ClassID"] not in ("2", "4"):
            return False
        return not any(int(row["StatPercentEditor_%d" % i]) for i in range(10)) and not self.links.get(item)

    def budget(self, item, column=None):
        row = self.sparse[item]
        level, quality, inv = int(row["ItemLevel"]), int(row["OverallQualityID"]), int(row["InventoryType"])
        if column is None:
            if inv in (1, 5, 7, 17, 20):
                column = 0
            elif inv in (3, 6, 8, 10, 12):
                column = 1
            elif inv in (2, 9, 11, 14, 16, 23):
                column = 2
            elif inv in (13, 21, 22):
                column = 3
            elif inv in (15, 25, 26, 28):
                column = 4
            else:
                return 0
        kind = {2: "Good", 3: "Superior", 4: "Epic", 5: "Epic"}.get(quality)
        points = self.rpp.get(level)
        if not kind or not points:
            return 0
        return float(points["%sF_%d" % (kind, column)])

    def stats(self, item):
        row, out = self.sparse[item], collections.Counter()
        budget = self.budget(item)
        for index in range(10):
            stat, pct = int(row["StatModifier_bonusStat_%d" % index]), int(row["StatPercentEditor_%d" % index])
            if not pct:
                continue
            amount = math.floor(pct * budget / 10000 + 0.5)
            if stat in STAT_NAMES:
                name = STAT_NAMES[stat]
                if name in RATING:
                    out[RATING[name][0]] += amount / RATING[name][1]
                else:
                    out[name] += amount
            elif stat in SKILL_STATS:
                out["skill"] += amount
            elif stat in SITUATIONAL:
                out["situational"] += amount
            else:
                self.unknown_stats[stat] += 1
        flags = int(row["Flags_4"])
        if flags & 0x200:
            out["sp"] += 2 * self.budget(item, 0)
        if flags & 0x400:
            heal = math.floor(3.75 * self.budget(item, 0) + 0.5)
            out["heal"] += heal
            out["spelldmg"] += heal // 3
        for effect in self.links.get(item, []):
            self.equip_effect(effect, out)
        armor = self.armor(item)
        if armor:
            out["armor"] += armor
        return out

    def equip_effect(self, effect, out):
        row = self.item_effect.get(effect)
        if not row:
            return
        trigger, spell = int(row["TriggerType"]), int(row["SpellID"])
        if trigger == 0:
            out["use"] = 1
            return
        if trigger != 1:
            out["proc"] = 1
            return
        name = self.spell_names.get(spell, "")
        effects = self.spell_effects.get(spell, [])
        if not (self.spells.get(spell) or {}).get("Description_lang", "").strip():
            # the client prints an "Equip:" line only for a spell with a text; these are WoW Forever's helpers for
            # what another line says ("more in Forest and Grassland areas"): situational, never scored
            for e in effects:
                if e["Effect"] == "6" and e["EffectAura"] in ("13", "135", "22", "99", "124", "85", "123", "29", "180"):
                    out["situational"] += abs(float(e["EffectBasePointsF"]))
            return
        proc_spell = any(e["EffectAura"] == "42" for e in effects)
        for e in effects:
            if e["Effect"] not in ("6", "35"):
                continue
            if proc_spell and e["EffectAura"] == "4":
                continue    # a dummy on a proc belongs to the proc ("three times as likely against Dwarves")
            aura, value, misc = int(e["EffectAura"]), float(e["EffectBasePointsF"]), int(e["EffectMiscValue_0"])
            if aura == 99:
                out["feralap" if "Feral" in name else "ap"] += value
            elif aura == 124:
                out["rap"] += value
            elif aura == 52:
                out["meleecrit"] += value   # melee and ranged attacks only (a rating counts for spells too)
            elif aura == 54:
                out["meleehit"] += value
            elif aura == 55:
                out["spellhit"] += value
            elif aura == 57:
                out["spellcrit"] += value
            elif aura == 13:
                if misc & 126 == 126:
                    out["spelldmg"] += value
                else:
                    for bit, school in SCHOOLS.items():
                        if misc & bit:
                            out[school] += value
            elif aura == 135:
                out["heal"] += value
            elif aura == 85 and misc == 0:
                out["mp5"] += value
            elif aura == 22:
                out["res"] += value
            elif aura == 30:
                out["skill"] += value
            elif aura == 42:
                out["proc"] = 1
            elif aura == 123 and e["EffectIndex"] == "0":
                out["pen"] += abs(value)        # "Your spells pierce N Magical Resistances"
            elif aura in (123, 29, 180, 226, 168):
                # a further piercing, a stat or spell damage that holds only in some zones, against one kind of
                # creature or while bleeding (Rune of Perfection, the Royal Seals, Rune of the Dawn, Fingerbreaker Stamp,
                # Tenets of the Silver Hand: 1% more damage against Undead)
                out["situational"] += abs(value)
            elif aura in (58, 130, 172, 144, 109, 134, 137):
                out["effect"] = 1   # run, swim or mount speed, falling, a spell's own trigger, mana regeneration while
                                    # casting (Polished Driftwood Icon), a stat by percent (Mystic Mushroom: 5% Spirit)
            elif aura in (4, 107, 108, 112, 31, 17, 15, 117, 77, 14, 10, 129, 154, 155, 245, 8, 23, 102, 131, 120, 56, 19, 87, 69, 43):
                out["effect"] = 1   # class talents' modifiers, run speed, stealth detection, thorns and the like
            else:
                self.unknown_auras[aura] += 1

    def armor(self, item):
        row, base = self.sparse[item], self.item[item]
        if base["ClassID"] != "4":
            return 0
        level, quality, inv, sub = int(row["ItemLevel"]), int(row["OverallQualityID"]), int(row["InventoryType"]), int(base["SubclassID"])
        if sub == 6:
            shield = self.armor_shield.get(level)
            return math.floor(float(shield["Quality_%d" % quality]) + 0.5) if shield else 0
        if sub not in (1, 2, 3, 4):
            return 0
        total = self.armor_total.get(level)
        location = self.armor_location.get(5 if inv == 20 else inv)     # a robe takes the chest's row (row 20 is all 0)
        if not total or not location or level not in self.armor_quality:
            return 0
        material = ("Cloth", "Leather", "Mail", "Plate")[sub - 1]
        modifier = float(location[("Clothmodifier", "Leathermodifier", "Chainmodifier", "Platemodifier")[sub - 1]])
        return math.floor(float(total[material]) * modifier * float(self.armor_quality[level]["Qualitymod_%d" % quality]) + 0.5)

    def weapon(self, item):
        row, base = self.sparse[item], self.item[item]
        if base["ClassID"] != "2":
            return None
        level, quality, inv, sub = int(row["ItemLevel"]), int(row["OverallQualityID"]), int(row["InventoryType"]), int(base["SubclassID"])
        if inv == 17:
            kind = "ItemDamageTwoHand"
        elif inv in (13, 21, 22):
            kind = "ItemDamageOneHand"
        elif sub == 19:
            kind = "ItemDamageWand"
        elif inv == 25:
            kind = "ItemDamageThrown"
        elif inv in (15, 26):
            kind = "ItemDamageRanged"
        else:
            return None
        levels = self.damage[kind].get(level)
        delay = int(row["ItemDelay"])
        if not levels or not delay or quality > 6:
            return None
        dps = float(levels["Quality_%d" % quality])
        if int(row["Flags_4"]) & 0x100:
            dps *= 0.7425 if inv == 17 else 2 / 3
        average = dps * delay / 1000
        variance = float(row["DmgVariance"])
        low, high = math.floor(average * (1 - variance / 2)), math.floor(average * (1 + variance / 2) + 0.5)
        return low, high, delay / 1000, (low + high) / 2 / (delay / 1000)


# ---------------------------------------------------------------------------------------------------------------
# Where items come from: AtlasLoot, read as data
# ---------------------------------------------------------------------------------------------------------------

RAID_COLLECTIONS = {"TierSets", "ZGSets", "AQSets", "Legendarys", "AQOpening", "SilithusAbyssal"}
# WoW Forever's raids, open since 9 December 2026: their loot is AtlasLoot's lists for them as they load for Forever
# (kind "fraid"). A boss whose list is empty has no confirmed loot yet. Classic's raids (kind "raid") are not in the game.
FOREVER_RAIDS = {"BarrowDeeps": "The Barrow Deeps", "HyjalSummit": "Hyjal Summit", "Onyxia": "Onyxia's Lair"}
# tier 1 tokens ("Corrupted Helm of the Warden"): the slot each names
TOKEN_SLOT = {"Helm": "HEAD", "Pauldrons": "SHOULDER", "Chestguard": "CHEST", "Gloves": "HANDS", "Leggings": "LEGS",
              "Boots": "FEET"}
TOKEN_LEVELS = 4    # how far a piece's item level may lie from its token's
RAID_FACTIONS = {"ZandalarTribe", "BroodOfNozdormu"}     # their rewards are earned in Zul'Gurub and Ahn'Qiraj
PVP_RANK = {"Armor", "Weapons", "ClassSets", "Insignia", "PvPMounts"}
PRETTY = {"Zul'Gurub": "Zul'Gurub", "TheRuinsofAhnQiraj": "Ruins of Ahn'Qiraj", "TheTempleofAhnQiraj": "Temple of Ahn'Qiraj",
          "LowerBlackrockSpire": "Lower Blackrock Spire", "UpperBlackrockSpire": "Upper Blackrock Spire",
          "DireMaulEast": "Dire Maul East", "DireMaulWest": "Dire Maul West", "DireMaulNorth": "Dire Maul North",
          "ScarletMonasteryGraveyard": "Scarlet Monastery Graveyard", "ScarletMonasteryLibrary": "Scarlet Monastery Library",
          "ScarletMonasteryArmory": "Scarlet Monastery Armory", "ScarletMonasteryCathedral": "Scarlet Monastery Cathedral",
          "CityofDalaran": "City of Dalaran", "HallofThanes": "Hall of Thanes", "RuinsofLordaeron": "Ruins of Lordaeron",
          "TheDrownedCity": "The Drowned City", "KroldokStronghold": "Kroldok Stronghold", "AlcazPrison": "Alcaz Prison",
          "BlackmawHold": "Blackmaw Hold", "ShapersTerrace": "The Shaper's Terrace", "HalfPintTavern": "Half Pint Tavern",
          "BarrowDeeps": "The Barrow Deeps", "HyjalSummit": "Hyjal Summit", "Onyxia": "Onyxia's Lair",
          "WorldEpics": "World drop (epic)",
          "AlteracValley": "Alterac Valley", "WarsongGulch": "Warsong Gulch", "ArathiBasin": "Arathi Basin",
          "FirstAid": "First Aid", "RoguePoisons": "Rogue poisons", "TheTempleOfAtal'Hakkar": "Sunken Temple",
          "BroodOfNozdormu": "Brood of Nozdormu", "Zul'Farrak": "Zul'Farrak"}


def pretty(key):
    return PRETTY.get(key) or re.sub(r"(?<=[a-z])(?=[A-Z])", " ", key)


def atlasloot_root():
    config = io.open(os.path.join(ROOT, "wf.config.psd1"), encoding="utf-8").read()
    match = re.search(r"ClientRoot\s*=\s*'([^']+)'", config)
    root = os.path.join(match.group(1), "Interface", "AddOns")
    if not os.path.isdir(os.path.join(root, "AtlasLootClassic_DungeonsAndRaids")):
        raise SystemExit("AtlasLoot is not installed in the client: %s" % root)
    return root


def atlasloot_version(root):
    toc = io.open(os.path.join(root, "AtlasLootClassic", "AtlasLootClassic.toc"), encoding="utf-8", errors="replace").read()
    match = re.search(r"## Version:\s*(\S+)", toc)
    return match.group(1) if match else "?"


# AtlasLoot's lists are Lua that choose WoW Forever's content as they load ("isForever and { ... } or nil", Forever's
# own crafting file, Forever-only bosses). So they are run here as the game would run them for Forever, each module's
# files as its _Camelot.toc names them, in a Lua 5.1 that has no files, no OS and nothing of Python, with small stand-ins
# for the few AtlasLoot and game functions they call; anything else they reach for stops the tool.
ATLASLOOT_FILES = [
    ("AtlasLootClassic_DungeonsAndRaids", "data.lua"),
    ("AtlasLootClassic_Crafting", "private.lua"), ("AtlasLootClassic_Crafting", "data-forever.lua"),
    ("AtlasLootClassic_Factions", "data.lua"),
    ("AtlasLootClassic_PvP", "private.lua"), ("AtlasLootClassic_PvP", "data.lua"),
    ("AtlasLootClassic_Collections", "private.lua"), ("AtlasLootClassic_Collections", "data.lua"),
]
ATLASLOOT_HARNESS = r"""
local faction = ...
local env = {}
for _, k in ipairs({ "string", "table", "math", "pairs", "ipairs", "select", "type", "tostring", "tonumber", "unpack",
                     "next", "setmetatable", "getmetatable", "rawget", "rawset", "error", "assert", "pcall" }) do
  env[k] = _G[k]
end
env._G = env
env.getfenv = function() return env end
env.format = string.format
env.ATLASLOOT_FOREVER = true
env.GetBuildInfo = function() return "1.60.1", "71346", "", 16001 end
env.UnitFactionGroup = function() return faction end
env.C_Seasons = false
env.C_Map = { GetAreaInfo = function(id) return ({ [796] = "Scarlet Monastery" })[id] or ("Area " .. id) end }
env.GetFactionInfoByID = function(id) return "Faction " .. id end
env.RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { colorStr = "ffffffff" } end })
for i, label in ipairs({ "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }) do
  env["FACTION_STANDING_LABEL" .. i] = label
end
local function names() return setmetatable({}, { __index = function(_, k) return k end }) end
local registry = { content = {}, files = {}, module = {} }
local Data = {}
Data.__index = Data
function Data:AddDifficulty(name, key)
  registry.diffs = (registry.diffs or 0) + 1
  registry.diffKey = registry.diffKey or {}
  registry.diffKey[registry.diffs] = type(key) == "string" and key or ""
  return registry.diffs
end
function Data:AddContentType(name) registry.content[#registry.content + 1] = name or "?"; return #registry.content end
function Data:AddItemTableType(name) return name end
function Data:AddExtraItemTableType(name) return name end
local function version(test) return function(self, v, yes, no) if test(1, v) then return yes or true end return no end end
local AtlasLoot = {
  IS_FOREVER = true, IS_CLASSIC = true, IS_RETAIL = true,
  CLASSIC_VERSION_NUM = 1, BC_VERSION_NUM = 2, WRATH_VERSION_NUM = 3, CURRENT_VERSION_NUM = 1,
  GetGameVersion = function() return 1 end,
  GameVersion_EQ = version(function(a, b) return a == b end), GameVersion_NE = version(function(a, b) return a ~= b end),
  GameVersion_GT = version(function(a, b) return a > b end), GameVersion_LT = version(function(a, b) return a < b end),
  GameVersion_GE = version(function(a, b) return a >= b end), GameVersion_LE = version(function(a, b) return a <= b end),
  ReturnForGameVersion = function(classic) return classic end,
  GetRetByFaction = function(self, horde, alliance) if faction == "Horde" then return horde end return alliance end,
  Locales = names(), IngameLocales = names(),
  Data = { Profession = { GetColorSkillRankNoSpell = function() return "" end },
           Requirements = { GetPvPRankName = function(rank) return "Rank " .. rank end, GetPvPRankIcon = function() return "" end } },
  ItemDB = { Add = function(self, addon)
    local d = setmetatable({}, Data)
    registry.files[#registry.files + 1] = d
    registry.module[d] = addon
    return d
  end },
}
setmetatable(AtlasLoot, { __index = function(_, k) error("AtlasLoot." .. tostring(k) .. " has no stand-in") end })
env.AtlasLoot = AtlasLoot
setmetatable(env, { __index = function(_, k)
  if type(k) == "string" and k:match("^[A-Z][A-Z0-9_]+$") then return k end   -- the game's strings, AtlasLoot's constants
  error("the global " .. tostring(k) .. " has no stand-in")
end })
local privates = {}
local function run(code, name, addon)
  local chunk, err = loadstring(code, "=" .. name)
  if not chunk then error(err) end
  setfenv(chunk, env)
  privates[addon] = privates[addon] or {}
  chunk(addon, privates[addon])
end
local function rows()
  local out = {}
  for _, d in ipairs(registry.files) do
    for key, entry in pairs(d) do
      if type(entry) == "table" and type(entry.items) == "table" and entry.TableType ~= "Set" then
        local content = entry.ContentType and registry.content[entry.ContentType] or ""
        for _, boss in pairs(entry.items) do
          if type(boss) == "table" then
            local sub = type(boss.name) == "string" and boss.name or ""
            for diff, list in pairs(boss) do
              if type(diff) == "number" and type(list) == "table" then
                for _, row in pairs(list) do
                  if type(row) == "table" and type(row[2]) == "number" and row[2] > 0 then
                    out[#out + 1] = registry.module[d] .. "\t" .. key .. "\t" .. content .. "\t" .. sub .. "\t" .. row[2]
                      .. "\t" .. (registry.diffKey and registry.diffKey[diff] or "")
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  return table.concat(out, "\n")
end
-- every boss of every list, in order, with how many items its lists hold (0: none known yet)
local function bosses()
  local out = {}
  for _, d in ipairs(registry.files) do
    for key, entry in pairs(d) do
      if type(entry) == "table" and type(entry.items) == "table" and entry.TableType ~= "Set" then
        for index, boss in ipairs(entry.items) do
          if type(boss) == "table" and type(boss.name) == "string" then
            local count = 0
            for diff, list in pairs(boss) do
              if type(diff) == "number" and type(list) == "table" then
                for _, row in pairs(list) do
                  if type(row) == "table" and type(row[2]) == "number" and row[2] > 0 then count = count + 1 end
                end
              end
            end
            out[#out + 1] = registry.module[d] .. "\t" .. key .. "\t" .. index .. "\t" .. boss.name .. "\t" .. count
          end
        end
      end
    end
  end
  return table.concat(out, "\n")
end
return run, rows, bosses
"""


ATLASLOOT_READ = {}


def atlasloot_rows(root):
    """(module, list key, content type, sub-list, number, side) for every row of AtlasLoot's lists, as WoW Forever loads
    them, for an Alliance and a Horde player both; side: "Alliance" or "Horde" for a row of a list's Alliance or Horde
    part (PvP rewards, battlegrounds' reputations), "" for the rest. Read once."""
    if root in ATLASLOOT_READ:
        return ATLASLOOT_READ[root][0]
    try:
        from lupa import lua51
    except ImportError:
        raise SystemExit("this tool needs lupa: run it with tools\\.venv\\Scripts\\python.exe (made by .\\wf.ps1 setup)")
    out, bosses = set(), {}
    for faction in ("Alliance", "Horde"):
        lua = lua51.LuaRuntime(unpack_returned_tuples=True, register_eval=False, register_builtins=False)
        run, rows, boss_rows = lua.execute(ATLASLOOT_HARNESS, faction)
        for addon, name in ATLASLOOT_FILES:
            run(io.open(os.path.join(root, addon, name), encoding="utf-8", errors="replace").read(), addon + "/" + name, addon)
        for line in rows().split("\n"):
            if line:
                module, key, content, sub, number, diff = line.split("\t")
                side = {"alliance": "Alliance", "horde": "Horde"}.get(diff, "")
                out.add((module, key, content, sub, int(number), side))
        for line in boss_rows().split("\n"):
            if line:
                module, key, index, name, count = line.split("\t")
                if key in FOREVER_RAIDS:
                    known = bosses.setdefault((key, int(index)), (name, 0))
                    bosses[(key, int(index))] = (name, max(known[1], int(count)))
    ATLASLOOT_READ[root] = (sorted(out), bosses)
    return ATLASLOOT_READ[root][0]


def raid_loot_extra(game):
    """[(raid key, boss, item)] from raid-loot-forever.txt: the drops two loot tables agree on that AtlasLoot does not
    list with that boss. Stops on a raid it does not know or an item whose name is not the game's."""
    out, keys = [], {name: key for key, name in FOREVER_RAIDS.items()}
    if not os.path.exists(RAID_LOOT):
        return out
    for number, line in enumerate(io.open(RAID_LOOT, encoding="utf-8"), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        raid, boss, item, name = line.split("|")
        item = int(item)
        if raid not in keys:
            raise SystemExit("raid-loot-forever.txt line %d: no raid %r" % (number, raid))
        if item not in game.sparse or game.name(item) != name:
            raise SystemExit("raid-loot-forever.txt line %d: %d is %r in the game's data, not %r" % (
                number, item, game.name(item) if item in game.sparse else None, name))
        out.append((keys[raid], boss, item))
    return out


def raid_bosses(root, extra=()):
    """{raid key: [(boss, items listed for it)]} for WoW Forever's raids, in AtlasLoot's order, with the items of
    raid-loot-forever.txt added to their bosses (a boss AtlasLoot does not name comes after its raid's others, before
    the trash)."""
    atlasloot_rows(root)
    out = collections.OrderedDict((key, []) for key in FOREVER_RAIDS)
    for (key, index), (name, count) in sorted(ATLASLOOT_READ[root][1].items(), key=lambda pair: (pair[0][0], pair[0][1])):
        out[key].append([name, count])
    for key, boss, item in extra:
        row = next((r for r in out[key] if r[0] == boss), None)
        if row is None:
            row = [boss, 0]
            trash = next((i for i, r in enumerate(out[key]) if r[0] == "Trash"), len(out[key]))
            out[key].insert(trash, row)
        row[1] += 1
    return collections.OrderedDict((key, [tuple(r) for r in rows]) for key, rows in out.items())


def sources(game, root):
    where = collections.defaultdict(list)     # item -> [(kind, text)]
    created = collections.defaultdict(list)
    for spell, effects in game.spell_effects.items():
        for e in effects:
            if e["Effect"] == "24" and int(e["EffectItemType"] or 0):
                created[spell].append(int(e["EffectItemType"]))
    counts = collections.Counter()

    sides = collections.defaultdict(set)     # item -> the sides of AtlasLoot's rows for it ("": either)

    def add(item, kind, text):
        if (kind, text) not in where[item]:
            where[item].append((kind, text))
            counts[kind] += 1
    for module, key, content, sub, number, side in atlasloot_rows(root):
        if module.endswith("Crafting"):
            for item in created.get(number, []):
                add(item, "crafted", pretty(key))
                sides[item].add("")
            continue
        sides[number].add(side)
        if module.endswith("DungeonsAndRaids"):
            if key in FOREVER_RAIDS:
                kind = "fraid"
            else:
                kind = "raid" if "Raid" in content else "dungeon"
            add(number, kind, pretty(key) + (": " + sub if sub else ""))
        elif module.endswith("Factions"):
            add(number, "raid" if key in RAID_FACTIONS else "reputation", pretty(key) + (" (" + sub + ")" if sub else ""))
        elif module.endswith("PvP"):
            if key in PVP_RANK:
                add(number, "pvp", "PvP rank reward" + (": " + sub if sub else ""))
            else:
                add(number, "reputation", pretty(key) + (" (" + sub + ")" if sub else ""))
        elif key in RAID_COLLECTIONS:
            add(number, "raid", pretty(key))
        elif key == "WorldEpics":
            add(number, "world", "World drop (epic)")
        elif key == "DungeonSets":
            add(number, "dungeon", "Dungeon set" + (": " + sub if sub else ""))
        else:
            add(number, "other", pretty(key) + (": " + sub if sub else ""))
    # A craft is kept out of the pre-raid lists when every recipe AtlasLoot's Forever list has for it needs a reagent
    # that AtlasLoot places only in raids (Lava Core and Fiery Core in Molten Core, Primal Bat Leather and Bloodvine in
    # Zul'Gurub). Where WoW Forever drops those is not known (Wowhead's tooltips show no source): "raidmat", not "raid".
    recipes = collections.defaultdict(list)
    for module, key, content, sub, number, side in atlasloot_rows(root):
        if module.endswith("Crafting"):
            for item in created.get(number, []):
                recipes[item].append(number)
    reagents = collections.defaultdict(list)
    for row in table("SpellReagents")[0].values():
        reagents[int(row["SpellID"])].extend(int(row["Reagent_%d" % k]) for k in range(8) if row["Reagent_%d" % k] != "0")

    def raid_only(item):
        kinds = {kind for kind, _ in where.get(item, [])}
        return bool(kinds) and kinds <= {"raid", "fraid"}
    for item, spells in recipes.items():
        needs = []
        for spell in spells:
            from_raids = [r for r in reagents.get(spell, []) if raid_only(r)]
            if not from_raids:
                break
            needs.append(from_raids)
        else:
            names = sorted({game.name(r) if r in game.sparse else str(r) for group in needs for r in group})
            where[item] = [(k, text) for k, text in where[item] if k != "crafted"]
            where[item].append(("raidmat", "Crafted; needs %s, which AtlasLoot lists only from raids" % ", ".join(names)))
            counts["crafted from raid materials"] += 1
    # the raid loot two loot tables agree on that AtlasLoot does not list with that boss (raid-loot-forever.txt)
    for key, boss, item in raid_loot_extra(game):
        add(item, "fraid", pretty(key) + ": " + boss)
        sides[item].add("")
        counts["raid loot from the loot tables"] += 1
    return where, counts, sides


# PvP sets whose pieces neither the game nor AtlasLoot marks with a side (WoW Forever's own : Champion's Battlegear is
# the Premier Mortarplate set, Lieutenant Commander's Battlegear the Premier Plate set) : the side the set's name says,
# by the ranks of the honour system. The Alliance's first, as "Knight-Champion's" holds the Horde's "Champion's".
RANK_PREFIXES = (
    ("Alliance", ("Knight-Champion's", "Knight-Captain's", "Knight-Lieutenant's", "Knight's", "Lieutenant Commander's",
                  "Commander's", "Field Marshal's", "Grand Marshal's", "Marshal's")),
    ("Horde", ("Stone Guard's", "Blood Guard's", "Legionnaire's", "Centurion's", "Champion's", "Lieutenant General's",
               "General's", "High Warlord's", "Warlord's")),
)


def rank_sides(game):
    """{item: side} for the pieces of the game's sets named for a rank of one side."""
    out = {}
    for info in game.item_sets.values():
        name = info["Name_lang"]
        side = next((s for s, prefixes in RANK_PREFIXES if any(name.startswith(p) for p in prefixes)), None)
        if side:
            for k in range(17):
                item = int(info.get("ItemID_%d" % k) or 0)
                if item:
                    out[item] = side
    return out


# Rewards of a quest only one side can hand in, which neither the item's flags nor AtlasLoot's lists say (0.39.2;
# Wowhead's WoW Forever pages, 16 Dec 2026: The Princess's Surprise (4363) is "Side: Alliance", its end King Magni
# Bronzebeard; The Princess Saved? (4004) says "Side: None" but ends at Thrall, in Orgrimmar)
QUEST_SIDE = {12543: "Alliance", 12548: "Alliance",     # Songstone of Ironforge, Magni's Will: The Princess's Surprise
              12544: "Horde", 12545: "Horde"}           # Thrall's Resolve, Eye of Orgrimmar: The Princess Saved?


def item_side(game, sides, item, ranks=None):
    """"Alliance" or "Horde" when only that side may have an item: the game's own flags first, else a quest only that
    side can hand in (QUEST_SIDE), else AtlasLoot lists it only in its lists' part for one side (a PvP rank reward, a
    battleground's reputation); None for both."""
    side = game.faction(item) if item in game.sparse else None
    if side:
        return side
    if item in QUEST_SIDE:
        return QUEST_SIDE[item]
    known = sides.get(item, set())
    if len(known) == 1 and "" not in known:
        return next(iter(known))
    return (ranks or {}).get(item)


def tier1(game, where):
    """WoW Forever's tier 1: each piece is bought with a token that drops in its raids ("Corrupted Helm of the
    Warden"). A token names its slot and is for the classes its AllowableClass names; its pieces are WoW Forever's own
    (numbered from 200000) set items of the same item level for one of those classes in that slot, no PvP reward.
    {piece: token}, every token: confirmed() says which pieces' tokens a boss is known to drop."""
    tokens = []
    for item, row in game.sparse.items():
        match = re.match(r"Corrupted (\w+) of the (\w+)$", row["Display_lang"])
        if match and match.group(1) in TOKEN_SLOT and int(row["OverallQualityID"]) == 4:
            tokens.append((TOKEN_SLOT[match.group(1)], int(row["AllowableClass"]), int(row["ItemLevel"]), item))
    out = {}
    for item, row in game.sparse.items():
        if item < 200000 or not int(row["ItemSet"]) or item not in game.item or is_pvp(game, where, item):
            continue
        slot, cls = INV_SLOT.get(int(row["InventoryType"])), int(row["AllowableClass"])
        if cls in (0, -1):
            continue
        for tslot, mask, level, token in tokens:
            # within a few levels of its token: build 71427 raised the helms to 70 and left their tokens at 68 (tier
            # 0.5 and the older copies lie at 58 to 63, well below every token)
            if tslot == slot and cls & mask == cls and abs(int(row["ItemLevel"]) - level) <= TOKEN_LEVELS:
                out[item] = token
    # a set is tier 1 only when each of its pieces has a token (tier 0.5 shoulders share the item level, not the rest)
    # (by the set's own list of pieces: older item level 60 copies carry some of the same set numbers)
    whole = set()
    for number, info in game.item_sets.items():
        listed = [int(info["ItemID_%d" % k]) for k in range(17) if int(info.get("ItemID_%d" % k) or 0)]
        if listed and all(i in out for i in listed):
            whole.update(listed)
    return {item: token for item, token in out.items() if item in whole}


def confirmed(where, tiers):
    """The tier 1 pieces whose token AtlasLoot places with a boss of WoW Forever's raids."""
    return {piece: token for piece, token in tiers.items() if any(k == "fraid" for k, _ in where.get(token, []))}


def racials(game):
    """{race: {"name", "side", "classes", "lines": [(spell name, its text, what the picks count of it)], "weights":
    {stat: factor}, "hit": {"attack": %, "spell": %}, "mana": %}} from each race's passive racials."""
    out = {}
    for race in PLAYABLE:
        info = game.races[race]
        entry = {"name": info["Name_lang"].replace("High Order ", "").replace("Windshaper ", ""), "file": info["ClientFileString"],
                 "side": game.side_of_race(race), "classes": sorted(game.race_classes.get(race, set()) & set(CLASSES)),
                 "lines": [], "weights": {}, "hit": {"attack": 0.0, "spell": 0.0}, "mana": 0.0}
        bit = game.race_bit(race)
        for spell, mask in sorted(game.skill_spells.get(RACE_SKILL[race], [])):
            if mask and not mask & bit:
                continue
            misc = game.spell_misc.get(spell)
            if not misc or not int(misc["Attributes_0"]) & 0x40:
                continue        # not a passive: a cooldown (Blood Fury, Berserking) is the same whatever is worn
            name = game.spell_names.get(spell, "")
            text = spell_text(game, spell) if (game.spells.get(spell) or {}).get("Description_lang", "").strip() else ""
            if not text:
                continue
            counted = []
            for e in game.spell_effects.get(spell, []):
                if e["Effect"] != "6":
                    continue
                aura, value, misc_value = int(e["EffectAura"]), float(e["EffectBasePointsF"]), int(e["EffectMiscValue_0"])
                if aura == 137 and misc_value in STAT_INDEX:
                    stat = STAT_INDEX[misc_value]
                    entry["weights"][stat] = entry["weights"].get(stat, 1.0) * (1 + value / 100)
                    counted.append("%s counts %g%% more" % ({"str": "Strength", "agi": "Agility", "sta": "Stamina",
                                                              "int": "Intellect", "spi": "Spirit"}[stat], value))
                elif aura == 133:
                    entry["weights"]["sta"] = entry["weights"].get("sta", 1.0) * (1 + value / 100)
                    entry["weights"]["health"] = entry["weights"].get("health", 1.0) * (1 + value / 100)
                    counted.append("Stamina counts %g%% more" % value)
                elif aura == 178 and misc_value == 0:
                    entry["mana"] += value
                    counted.append("Intellect counts %g%% more for a class with mana" % value)
                elif aura == 54:
                    entry["hit"]["attack"] += value
                    counted.append("attacks need %g%% less hit from gear" % value)
                elif aura == 55:
                    entry["hit"]["spell"] += value
                    counted.append("spells need %g%% less hit from gear" % value)
            entry["lines"].append((name, text, "; ".join(dict.fromkeys(counted))))
        out[race] = entry
    return out


def race_weights(weights, racial, cls):
    """A spec's weights with a race's racials: a stat by percent, health, mana (intellect, for a class with mana)."""
    out = dict(weights)
    for stat, factor in racial["weights"].items():
        if stat in out:
            out[stat] = out[stat] * factor
    if racial["mana"] and cls in MANA_CLASSES and "int" in out:
        out["int"] = out["int"] * (1 + racial["mana"] / 100)
    return out


DOLL = [(1, "HEAD"), (2, "NECK"), (3, "SHOULDER"), (15, "BACK"), (5, "CHEST"), (9, "WRIST"), (10, "HANDS"), (6, "WAIST"),
        (7, "LEGS"), (8, "FEET"), (11, "FINGER"), (12, "FINGER"), (13, "TRINKET"), (14, "TRINKET"), (16, "MAINHAND"),
        (17, "OFFHAND"), (18, "RANGED")]


def assemble(slots, candidates, hit_weight, target, limit_of=lambda item: (0, 0)):
    """Picks for the doll's slots: each slot's candidates are (item, value without hit, hit %), best first. The whole
    set's hit counts only up to `target`: start from each slot's best, then change one slot at a time while that makes
    the set better. No item twice, and no more of an equip limit than the game lets a character wear (0.39.2: one of
    The Watchers' signets, one crafted tier piece; `limit_of(item)` -> (category, how many), (0, 0) for none).
    {doll slot: item}."""
    chosen, used, worn = {}, set(), collections.Counter()

    def fits(item, leaving=None):
        category, most = limit_of(item)
        if not category:
            return True
        return worn[category] - (1 if leaving and limit_of(leaving)[0] == category else 0) < most

    def wear(item, count):
        category = limit_of(item)[0]
        if category:
            worn[category] += count
    for slot in slots:
        for candidate in candidates.get(slot, []):
            if candidate[0] not in used and fits(candidate[0]):
                chosen[slot] = candidate
                used.add(candidate[0])
                wear(candidate[0], 1)
                break
    value = sum(c[1] for c in chosen.values())
    hit = sum(c[2] for c in chosen.values())
    best = value + hit_weight * min(hit, target)
    for _ in range(30):
        better = False
        for slot in slots:
            current = chosen.get(slot)
            for candidate in candidates.get(slot, []):
                if candidate[0] in used or not fits(candidate[0], current and current[0]):
                    continue        # worn already, here or in the other ring or trinket slot, or its limit is reached
                new_value = value - (current[1] if current else 0) + candidate[1]
                new_hit = hit - (current[2] if current else 0) + candidate[2]
                total = new_value + hit_weight * min(new_hit, target)
                if total > best + 1e-6:
                    if current:
                        used.discard(current[0])
                        wear(current[0], -1)
                    used.add(candidate[0])
                    wear(candidate[0], 1)
                    chosen[slot], current = candidate, candidate
                    value, hit, best, better = new_value, new_hit, total, True
        if not better:
            break
    return {slot: c[0] for slot, c in chosen.items()}


# ---------------------------------------------------------------------------------------------------------------
# The guides
# ---------------------------------------------------------------------------------------------------------------

def norm(text):
    return re.sub(r"[^a-z0-9]", "", text.lower())


def read_guides(game):
    guides, spec, problems = {}, None, []
    by_name = collections.defaultdict(list)
    for item, row in game.sparse.items():
        by_name[norm(row["Display_lang"])].append(item)
    for number, line in enumerate(io.open(GUIDES, encoding="utf-8"), 1):
        line = line.rstrip("\n")
        if not line or line.startswith("# "):
            continue
        if line.startswith("#"):
            key, updated, author = line[1:].split("|")
            spec = guides[key] = {"updated": updated, "author": author, "rows": [], "weights": "", "notes": []}
            continue
        fields = line.split("|")
        if fields[0] == "W":
            spec["weights"] = fields[1]
            continue
        if fields[0] in ("E", "N"):
            spec["notes"].append("|".join(fields[1:]))
            continue
        kind, slot, order, item, name, source = fields[:6]
        heading = fields[6] if len(fields) > 6 else ""
        if item == "-":
            found = by_name.get(norm(name), [])
            if len(found) != 1:
                raise SystemExit("guides line %d: no number for %r, and the name names %d items" % (number, name, len(found)))
            item = found[0]
            problems.append("line %d: %s had no item number; by its name it is %d" % (number, name, item))
        item = int(item)
        if item not in game.sparse:
            problems.append("line %d: %s (%d) is not in this build's item data nor in the server's hotfixes yet" % (number, name, item))
        else:
            wanted, got = norm(re.sub(r"\(.*?\)", "", name)), norm(game.name(item))
            close = wanted.startswith(got) or got.startswith(wanted) or edit_distance(wanted, got) <= 2 or \
                (wanted.endswith("ofthebear") and wanted.startswith(got))
            if not close:
                raise SystemExit("guides line %d: %d is %r in the game, the guide says %r" % (number, item, game.name(item), name))
            if wanted != got:
                problems.append("line %d: the guide's %r is %r in the game (%s)" % (
                    number, name, game.name(item), "a random enchantment's suffix" if wanted.startswith(got) and len(wanted) > len(got) else "spelling"))
        suffix = ""
        if item in game.sparse:
            match = re.match(re.escape(game.name(item)) + r"\s+(of .+)$", name)
            suffix = match.group(1) if match else ""
        spec["rows"].append({"kind": kind, "slot": slot, "order": int(order), "item": item, "source": source, "heading": heading,
                             "suffix": suffix})
    return guides, problems


def edit_distance(a, b):
    if abs(len(a) - len(b)) > 2:
        return 3
    previous = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        current = [i]
        for j, cb in enumerate(b, 1):
            current.append(min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (ca != cb)))
        previous = current
    return previous[-1]


# ---------------------------------------------------------------------------------------------------------------
# The check against Wowhead's tooltips
# ---------------------------------------------------------------------------------------------------------------

# Wowhead's WoW Forever guides (tools\data\gear-guides\wowhead-wowf.txt, read in the user's own Chrome)
WH_SKIP = {"Reals Vendor", "Best Enchants", "Item Sets", "Sets far behind"}   # a vendor, enchants, set summaries
WH_VARIANT = [("melee-weaving", "Melee weaving"), ("full-melee", "Full melee"), ("general-dps", "General"),
              ("target-or-zone-specific-dps", "Against one kind or in one zone")]
WH_PLAIN = {"bis", "great", "good", "option", "optional"}
WH_RANKS = {"B": "BiS", "R": "Great", "G": "Good", "O": "Option"}
MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


def wh_key(path):
    """druid/feral/bis-gear-tank -> feral-tank-druid; hunter/beast-mastery/bis-gear -> beast-mastery-hunter"""
    cls, spec, page = path.split("/")
    if cls == "druid" and spec == "feral":
        return "feral-%s-druid" % page.rsplit("-", 1)[1]
    return "%s-%s" % (spec, cls)


def wh_date(text):
    year, month, day = (int(part) for part in text.split("/"))
    return "%d %s %d" % (day, MONTHS[month - 1], year)


def wh_rank(word):
    """A rank cell: B (best), R (great), G (good), O (an option), with the guide's own words when they say more
    ("BiS against Undead", "Offensive BiS"). "-": a table without ranks ("Other options")."""
    if word == "-":
        return "O", ""
    if len(word) == 1:
        if word not in WH_RANKS:
            raise SystemExit("wowhead: an unknown rank %r" % word)
        return word, ""
    text = word[1:-1].replace("]", " ").strip()
    text = re.sub(r"\b(BiS|BIS|Bis|Great|Good|Option)(?=[A-Z])", r"\1 ", text)    # "GreatHit": two lines of the cell
    low = text.lower()
    if "near bis" in low or "alternative bis" in low:
        code = "R"
    elif "bis" in low:
        code = "B"
    elif "great" in low:
        code = "R"
    elif "good" in low:
        code = "G"
    else:
        code = "O"
    return code, ("" if re.sub(r"[^a-z]", "", low) in WH_PLAIN else text)


def wh_words(text):
    """What a Wowhead item cell says besides the name: "of Shadow Wrath", "+1% Hit". The words that join two items in
    one cell ("(Alliance) or (Horde)", "and", "/", "(with )") are left out."""
    text = re.sub(r"\((Alliance|Horde)\)|\(with\s*\)", " ", text)
    text = re.sub(r"(^|\s)(or|and|with|/|-)(?=\s|$)", " ", text)
    text = re.sub(r"(Hit)(?=[A-Z])", r"\1; ", text)      # "+0.9% HitBind on Pickup": two lines of the cell
    text = re.sub(r"^\((.+)\)$", r"suffixes: \1", re.sub(r"\s+", " ", text).strip())
    return text


def read_wowhead():
    """[spec] = {path, author, updated, heading, variants, rows: {slot, variant, item, code, note, line}}"""
    guides, spec, last = {}, None, None
    for number, line in enumerate(io.open(WOWHEAD, encoding="utf-8"), 1):
        line = line.rstrip("\n")
        if not line or line.startswith("# ") or line.startswith("WOWHEAD-FOREVER-GEAR") or line == "END":
            continue
        if line.startswith("#"):
            path, author, updated, heading = line[1:].split("|", 3)
            spec = guides[wh_key(path)] = {"path": path, "author": author, "updated": wh_date(updated),
                                           "heading": heading, "rows": [], "variants": []}
            last = None
            continue
        kind, slot, tab, columns, cells = line.split("|")
        if kind != "T" or spec is None:
            raise SystemExit("wowhead line %d: not a table line" % number)
        if slot in WH_SKIP or "-sources-" in tab:
            continue        # a vendor, enchants, set summaries, the guide's own summary tabs
        if slot == "Other options":
            if not last:
                raise SystemExit("wowhead line %d: other options of no slot" % number)
            slot = last
        else:
            last = slot
        variant = ""
        if tab:
            names = [name for suffix, name in WH_VARIANT if tab.endswith(suffix)]
            if not names:
                raise SystemExit("wowhead line %d: an unknown tab %r" % (number, tab))
            variant = names[0]
            if variant not in spec["variants"]:
                spec["variants"].append(variant)
        first = columns.split("/")[0] if columns else ""
        extra = first if first and first not in ("rank", "item") else ""      # "niche"
        for cell in cells.split(","):
            match = re.fullmatch(r"(\(.*?\)|[A-Z]|-)(\d+)(?:~(.*))?", cell)
            if not match:
                raise SystemExit("wowhead line %d: cannot read %r" % (number, cell))
            code, note = wh_rank(match.group(1))
            words = wh_words(match.group(3) or "")
            note = "; ".join(x for x in (note or extra, words) if x)
            spec["rows"].append({"slot": slot, "variant": variant, "item": int(match.group(2)), "code": code,
                                 "note": note, "line": number, "with": "(with" in (match.group(3) or "")})
    return guides


def wh_main(groups):
    """A slot's Wowhead lists by variant: the one shown first ("" or the guide's first tab), and the others."""
    main = "" if "" in groups else next(iter(groups))
    return main, [(name, rows) for name, rows in groups.items() if name != main]


# Wowhead's raid sets (tools\data\gear-guides\wowhead-raid-wowf.txt, read in the user's own Chrome on 16 Dec 2026)
# a doll slot (the game's inventory slot number) -> the page slots an item there may stand in
DOLL_SLOTS = {1: {"HEAD"}, 2: {"NECK"}, 3: {"SHOULDER"}, 5: {"CHEST"}, 6: {"WAIST"}, 7: {"LEGS"}, 8: {"FEET"},
              9: {"WRIST"}, 10: {"HANDS"}, 11: {"FINGER"}, 12: {"FINGER"}, 13: {"TRINKET"}, 14: {"TRINKET"},
              15: {"BACK"}, 16: {"MAINHAND", "TWOHAND"}, 17: {"OFFHAND"}, 18: {"RANGED"}}


def read_wowhead_raid():
    """[spec] = {path, author, updated, heading, sets: [{name, how, cells: [(doll slot, [items])], line}], none: why
    the page has no raid set ("" when it has)}"""
    guides, spec = {}, None
    for number, line in enumerate(io.open(WOWHEAD_RAID, encoding="utf-8"), 1):
        line = line.rstrip("\n")
        if not line or line.startswith("# ") or line.startswith("WOWHEAD-FOREVER-RAID") or line == "END":
            continue
        if line.startswith("#"):
            path, author, updated, heading = line[1:].split("|", 3)
            spec = guides[wh_key(path)] = {"path": path, "author": author, "updated": wh_date(updated),
                                           "heading": heading, "sets": [], "none": ""}
            continue
        if spec is None:
            raise SystemExit("wowhead raid line %d: before any page" % number)
        if line.startswith("N|"):
            spec["none"] = line[2:]
            continue
        kind, name, how, cells = line.split("|", 3)
        if kind != "S" or not name or any(s["name"] == name for s in spec["sets"]):
            raise SystemExit("wowhead raid line %d: not a set line, or a set named twice" % number)
        pairs = []
        for cell in cells.split(","):
            match = re.fullmatch(r"(\d+):(\d+(?:\+\d+)*)", cell)
            if not match or int(match.group(1)) not in DOLL_SLOTS:
                raise SystemExit("wowhead raid line %d: cannot read %r" % (number, cell))
            pairs.append((int(match.group(1)), [int(i) for i in match.group(2).split("+")]))
        spec["sets"].append({"name": name, "how": how, "cells": pairs, "line": number})
    for key, spec in guides.items():
        if bool(spec["sets"]) == bool(spec["none"]):
            raise SystemExit("wowhead raid: %s has %s" % (key, "sets and a reason for none" if spec["sets"] else "nothing"))
    return guides


FLAGS = ("proc", "use", "effect")


def check_tooltips(game):
    """Each item of wowhead-tooltips.txt worked out from the tables; stop on any difference not marked known. Set
    bonus lines are compared word for word."""
    lines, set_lines = [], []
    for number, line in enumerate(io.open(TOOLTIPS, encoding="utf-8"), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        fields = line.split("|")
        if fields[0] == "set":
            item, pieces, want = int(fields[1]), int(fields[2]), fields[3]
            got = [spell_text(game, spell) for threshold, spell in game.set_spells.get(int(game.sparse[item]["ItemSet"]), [])
                   if threshold == pieces]
            if want not in got:
                raise SystemExit("tooltips line %d: %s's (%d) set bonus reads %r here, the tooltip %r" % (
                    number, game.name(item), pieces, got, want))
            set_lines.append((item, pieces))
            continue
        item, name, shown = int(fields[0]), fields[1], fields[2].split()
        known = fields[3][len("known: "):] if len(fields) > 3 else ""
        allowed = set(known.split(":")[0].split(",")) if known else set()
        if item not in game.sparse or game.name(item) != name:
            raise SystemExit("tooltips line %d: %d is %r in the game's data" % (number, item, game.name(item) if item in game.sparse else None))
        want, want_flags, want_damage = {}, set(), None
        for word in shown:
            if "=" not in word:
                want_flags.add(word)
            elif word.startswith("dmg="):
                low_high, speed = word[4:].split("@")
                low, high = low_high.split("-")
                want_damage = (int(low), int(high), float(speed))
            else:
                key, value = word.split("=")
                want[key] = float(value)
        stats, weapon = game.stats(item), game.weapon(item)
        got = {key: round(value, 2) for key, value in merged(stats).items() if key not in FLAGS and value}
        got_flags = {key for key in FLAGS if stats.get(key)}
        got_damage = weapon and (weapon[0], weapon[1], weapon[2])
        differences = []    # (key, text)
        for key in sorted(set(want) | set(got)):
            if abs(want.get(key, 0) - got.get(key, 0)) > 0.051:
                differences.append((key, "%s %g, worked out %g" % (key, want.get(key, 0), got.get(key, 0))))
        if want_flags != got_flags:
            differences.append(("effects", "effects %s, worked out %s" % (sorted(want_flags), sorted(got_flags))))
        if want_damage != got_damage:
            differences.append(("damage", "damage %s, worked out %s" % (want_damage, got_damage)))
        unexplained = [text for key, text in differences if key not in allowed]
        if unexplained:
            raise SystemExit("tooltips line %d, %s: the tooltip shows %s" % (number, name, "; ".join(unexplained)))
        differences = [text for key, text in differences]
        lines.append((item, name, differences, known))
    return lines, set_lines


# ---------------------------------------------------------------------------------------------------------------
# Ranking
# ---------------------------------------------------------------------------------------------------------------

def usable(game, cls, item):
    row, base = game.sparse[item], game.item[item]
    mask = int(row["AllowableClass"])
    if mask not in (0, -1) and not mask & (1 << (cls - 1)):
        return False
    sub = int(base["SubclassID"])
    if base["ClassID"] == "4":
        return sub in ARMOUR[cls]
    if base["ClassID"] == "2":
        return sub in WEAPONS[cls]
    return False


def page_slots(game, cls, item, guide_slot=""):
    """The page slots an item can stand in for a class."""
    slot = INV_SLOT.get(int(game.sparse[item]["InventoryType"]))
    if slot == "ONEHAND":
        if "off" in guide_slot.lower():
            return ["OFFHAND"]
        return ["MAINHAND", "OFFHAND"] if cls in DUAL_WIELD else ["MAINHAND"]
    if slot == "OFFHAND" and game.item[item]["ClassID"] == "2" and cls not in DUAL_WIELD:
        return []
    return [slot] if slot else []


def merged(stats, role=None):
    """Crit and hit as one number: a rating counts for attacks and spells; an aura only for its own kind. With no role
    (the tooltip check), every kind is added up, as a tooltip shows them."""
    out = collections.Counter(stats)
    attacks = role in (None, "melee", "ranged", "tank")
    spells = role in (None, "caster", "healer")
    for kind, wanted in (("melee", attacks), ("spell", spells)):
        for stat in ("crit", "hit"):
            value = out.pop(kind + stat, 0)
            if wanted:
                out[stat] += value
    return out


def score(weights, stats, weapon, slot, role):
    total = 0.0
    for name, value in merged(stats, role).items():
        key = "def_" if name == "def" else name
        if key == "armor":
            total += weights.get("armor", 0) * value
        elif key in weights:
            total += weights[key] * value
    if weapon:
        dps = weapon[3]
        if slot == "TWOHAND":
            total += weights.get("weapon_2h", weights.get("weapon_mh", 0)) * dps
        elif slot == "MAINHAND":
            total += weights.get("weapon_mh", 0) * dps
        elif slot == "OFFHAND":
            total += weights.get("weapon_oh", 0) * dps
        elif slot == "RANGED":
            total += weights.get("weapon_r", 0) * dps
    return total


def is_pvp(game, where, item):
    """A PvP reward: a rank on the item, AtlasLoot's PvP rank lists, or WoW Forever's "Premier" PvP gear."""
    row = game.sparse[item]
    return bool(int(row["RequiredPVPRank"])) or row["Display_lang"].startswith("Premier ") or \
        any(kind == "pvp" for kind, _ in where.get(item, []))


def gear(game, item):
    """Gear a level 60 might wear: uncommon to epic, item level 45 to 80, no test item."""
    row = game.sparse[item]
    if item not in game.item or game.item[item]["ClassID"] not in ("2", "4"):
        return False
    if int(row["OverallQualityID"]) not in (2, 3, 4) or int(row["RequiredLevel"]) > 60:
        return False
    if not 45 <= int(row["ItemLevel"]) <= 80:
        return False
    return not re.search(r"\bTest\b|^Monster - |\[PH\]|^OLD|Deprecated|^zz|Unused|^Bulk ", row["Display_lang"])


def pre_raid(game, where, guide_items, item):
    """In the pre-raid lists: a guide's pick always; else gear (see gear()) that is no PvP reward, not only raid loot,
    and either placed by AtlasLoot's lists or WoW Forever's own (sent by its server, or numbered from 200000)."""
    if item in guide_items:
        return True
    if not gear(game, item) or is_pvp(game, where, item):
        return False
    kinds = {kind for kind, _ in where.get(item, [])}
    if kinds and kinds <= {"raid", "raidmat", "fraid"}:
        return False
    if not kinds and item not in game.before_raids():
        return False        # placed by no list and new with the raids' build: a raid boss's loot nobody has listed yet
    return bool(kinds - {"raid", "raidmat", "fraid"}) or item in game.hotfixed or item >= 200000


RAID_LEVEL = 65         # WoW Forever's raid loot (The Barrow Deeps, Hyjal Summit, Onyxia's Lair, tier 1) is item level 65
BEFORE_RAIDS = 71139    # the last build read before the raids opened: an item its tables (and hotfixes) did not have,
                        # that no list places, came with the raids


PAIRED = ("FINGER", "TRINKET")     # the page's best two for these slots are worn together


def worn_together(game, pairs):
    """[(value, item)] best first, the second moved down when the game would not let it be worn with the first (an
    equip limit they share, such as two of The Watchers' signets): the next that may takes its place. (0.39.2)"""
    def limit(item):
        category, most = game.limit_of(item)
        return category if most == 1 else 0
    if len(pairs) < 3 or not limit(pairs[0][1]) or limit(pairs[0][1]) != limit(pairs[1][1]):
        return pairs
    for index in range(2, len(pairs)):
        if limit(pairs[index][1]) != limit(pairs[0][1]):
            return pairs[:1] + [pairs[index]] + [p for k, p in enumerate(pairs[1:], 1) if k != index]
    return pairs


def raid_loot(game, where, tiers, item):
    """In the raid lists besides the pre-raid ones: gear AtlasLoot places in WoW Forever's raids, and tier 1."""
    if item in tiers:
        return gear(game, item)
    return gear(game, item) and not is_pvp(game, where, item) and any(k == "fraid" for k, _ in where.get(item, []))


# ---------------------------------------------------------------------------------------------------------------
# Sets
# ---------------------------------------------------------------------------------------------------------------

DUNGEON1 = {"Battlegear of Valor": 1, "Lightforge Armor": 2, "Beaststalker Armor": 3, "Shadowcraft Armor": 4,
            "Vestments of the Devout": 5, "The Elements": 7, "Magister's Regalia": 8, "Dreadmist Raiment": 9,
            "Wildheart Raiment": 11}
DUNGEON2 = {"Battlegear of Heroism": 1, "Soulforge Armor": 2, "Beastmaster Armor": 3, "Darkmantle Armor": 4,
            "Vestments of the Virtuous": 5, "The Five Thunders": 7, "Sorcerer's Regalia": 8, "Deathmist Raiment": 9,
            "Feralheart Raiment": 11}


def duration_text(ms):
    seconds = ms / 1000
    if seconds >= 3600 and seconds % 3600 == 0:
        hours = int(seconds // 3600)
        return "%d hour%s" % (hours, "" if hours == 1 else "s")
    if seconds >= 60 and seconds % 60 == 0:
        return "%d min" % (seconds // 60)
    return "%g sec" % seconds


def number_text(value):
    return str(int(value)) if value == int(value) else ("%.1f" % value).rstrip("0").rstrip(".")


VARIABLE = re.compile(r"\$(\d*)([sSmMoOdDhHuUnNtT])(\d?)")


def spell_text(game, spell):
    """A spell's description with the game's numbers filled in, as its tooltip shows it. A text that still holds a
    variable afterwards (a condition, a plural, a radius) gives the spell's name and "(see the item's tooltip)"."""
    text = (game.spells.get(spell) or {}).get("Description_lang", "") or game.spell_names.get(spell, "")

    def effect(of, index):
        for e in game.spell_effects.get(of, []):
            if int(e["EffectIndex"]) == index - 1:
                return e
        return None

    def duration(of):
        misc = game.spell_misc.get(of)
        row = misc and game.durations.get(int(misc["DurationIndex"]))
        return int(row["Duration"]) if row and int(row["Duration"]) > 0 else None

    def value(of, letter, index, signed=False):
        letter = letter.lower()
        if letter in "sm":
            # shown alone, an amount loses its sign ("by 30 sec."); in a sum it keeps it: "${$m1/-1000} sec." is 30
            e = effect(of, index or 1)
            return e and (float(e["EffectBasePointsF"]) if signed else abs(float(e["EffectBasePointsF"])))
        if letter == "o":
            e, ms = effect(of, index or 1), duration(of)
            period = e and int(e["EffectAuraPeriod"])
            return e and ms and period and abs(float(e["EffectBasePointsF"])) * (ms // period)
        if letter == "t":
            e = effect(of, index or 1)
            return e and int(e["EffectAuraPeriod"]) and int(e["EffectAuraPeriod"]) / 1000
        options = game.aura_options.get(of)
        if letter == "h":
            return options and int(options["ProcChance"]) or None
        if letter == "u":
            return options and int(options["CumulativeAura"]) or None
        if letter == "n":
            return options and int(options["ProcCharges"]) or None
        return None

    def plain(match):
        of = int(match.group(1)) if match.group(1) else spell
        letter, index = match.group(2), int(match.group(3)) if match.group(3) else 0
        if letter.lower() == "d":
            ms = duration(of)
            return duration_text(ms) if ms else match.group(0)
        if letter == "s":
            e = effect(of, index or 1)
            spread = e and float(e["Variance"] or 0)
            if spread:      # a random amount: "heal for 88 to 132" (base 110, variance 0.4)
                base = abs(float(e["EffectBasePointsF"]))
                return "%s to %s" % (number_text(round(base * (1 - spread / 2))), number_text(round(base * (1 + spread / 2))))
        number = value(of, letter, index)
        return number_text(number) if number else match.group(0)

    def cooldown(match):
        # a number of seconds: the text says "sec" itself ("Can only occur once every $proccooldown sec.")
        options = game.aura_options.get(spell)
        ms = options and int(options["ProcCategoryRecovery"])
        return number_text(ms / 1000) if ms else match.group(0)

    def in_sum(m):
        if m.group(2).lower() in "sm":
            number = value(int(m.group(1)) if m.group(1) else spell, m.group(2), int(m.group(3)) if m.group(3) else 0, True)
            return "(%r)" % number if number is not None else "?"
        text = plain(m)
        return text if not text.startswith("$") else "?"

    def expression(match):
        inner = VARIABLE.sub(in_sum, match.group(1))
        inner = re.sub(r"\$proccooldown", lambda m: str((int(game.aura_options[spell]["ProcCategoryRecovery"]) / 1000)
                                                         if spell in game.aura_options else "?"), inner)
        if not re.fullmatch(r"[0-9.+\-*/() ]+", inner):
            return match.group(0)
        try:
            number = eval(inner, {"__builtins__": {}}, {})    # digits and + - * / ( ) only, checked above
        except (SyntaxError, ZeroDivisionError):
            return match.group(0)
        places = match.group(2)
        return ("%." + places[1:] + "f") % number if places else number_text(number)

    def scaled(match):      # "$/1000;s1": the value divided (or "$*2;s1" multiplied)
        number = value(int(match.group(3)) if match.group(3) else spell, match.group(4), int(match.group(5) or 0))
        if not number:
            return match.group(0)
        factor = float(match.group(2))
        return number_text(number / factor if match.group(1) == "/" else number * factor)

    text = re.sub(r"\$([/*])(\d+);(\d*)([sSmMoO])(\d?)", scaled, text)
    text = re.sub(r"\$\{([^{}]*)\}(\.\d)?", expression, text)
    text = re.sub(r"\$proccooldown", cooldown, text)
    text = VARIABLE.sub(plain, text)
    text = re.sub(r"\s+", " ", text).strip()
    if "$" in text or not text:
        game.unresolved_texts += 1
        return "%s (see the item's tooltip)" % game.spell_names.get(spell, "?")
    return text


def item_sets(game, where, tiers=None):
    pieces = collections.defaultdict(list)
    for item, row in game.sparse.items():
        number = int(row["ItemSet"])
        if number and item in game.item:
            pieces[number].append(item)
    out = []
    for number, items in sorted(pieces.items()):
        info = game.item_sets.get(number)
        if not info:
            continue
        items = sorted(items, key=lambda i: (SLOTS.index(INV_SLOT.get(int(game.sparse[i]["InventoryType"]), "HEAD")) if INV_SLOT.get(int(game.sparse[i]["InventoryType"])) in SLOTS else 99, i))
        levels = [int(game.sparse[i]["ItemLevel"]) for i in items]
        if max(levels) < 45 or len(items) < 2:
            continue
        name = info["Name_lang"]
        listed = [int(info["ItemID_%d" % k]) for k in range(17) if int(info.get("ItemID_%d" % k) or 0)]
        if tiers and listed and all(i in tiers for i in listed):
            items = [i for i in items if i in listed]       # not the older item level 60 copies
        kinds = {kind for i in items for kind, _ in where.get(i, [])}
        if tiers and listed and all(i in tiers for i in listed):
            kind = "tier1"
        elif name in DUNGEON1:
            kind = "dungeon1"
        elif name in DUNGEON2:
            kind = "dungeon2"
        elif any(int(game.sparse[i]["RequiredPVPRank"]) or game.sparse[i]["Display_lang"].startswith("Premier ") for i in items):
            kind = "pvp"
        elif kinds and kinds <= {"raid"}:
            kind = "raid"
        elif "crafted" in kinds:
            kind = "crafted"
        else:
            kind = "other"
        mask = 0
        for i in items:
            m = int(game.sparse[i]["AllowableClass"])
            mask |= (m if m not in (0, -1) else 0)
        owner = DUNGEON1.get(name) or DUNGEON2.get(name)
        if owner:
            mask = 1 << (owner - 1)
        bonuses = sorted((threshold, spell_text(game, spell)) for threshold, spell in game.set_spells.get(number, []))
        out.append({"id": number, "name": name, "kind": kind, "classes": mask, "items": items, "bonuses": bonuses,
                    "level": max(levels)})
    return out


# ---------------------------------------------------------------------------------------------------------------
# Building it all
# ---------------------------------------------------------------------------------------------------------------

def build():
    game = Game()
    tooltips, set_checks = check_tooltips(game)
    root = atlasloot_root()
    where, source_counts, sides = sources(game, root)
    tiers = tier1(game, where)
    tiers_known = confirmed(where, tiers)
    race_info = racials(game)
    extra = raid_loot_extra(game)
    bosses = raid_bosses(root, extra)
    side_cache, ranks = {}, rank_sides(game)

    def side_of(item):
        if item not in side_cache:
            side_cache[item] = item_side(game, sides, item, ranks)
        return side_cache[item]
    guides, problems = read_guides(game)
    wowhead = read_wowhead()
    wowhead_raid = read_wowhead_raid()
    spec_keys = [s[0] for s in SPECS]
    if set(wowhead_raid) != set(wowhead):
        raise SystemExit("Wowhead's raid read and its pre-raid read name other pages: %s" % ", ".join(
            sorted(set(wowhead_raid) ^ set(wowhead))))
    for key in spec_keys:
        if key not in guides:
            if key not in wowhead:
                raise SystemExit("no guide for %s" % key)
            guides[key] = {"updated": "", "author": "", "rows": [], "weights": "", "notes": [], "none": True}
    if set(wowhead) - set(spec_keys):
        raise SystemExit("Wowhead guides for no spec here: %s" % ", ".join(sorted(set(wowhead) - set(spec_keys))))
    guide_items = {row["item"] for g in guides.values() for row in g["rows"]}
    guide_items |= {row["item"] for g in wowhead.values() for row in g["rows"]}
    guide_sources = {}
    for g in guides.values():
        for row in g["rows"]:
            guide_sources.setdefault(row["item"], row["source"])

    stats_cache, weapon_cache = {}, {}

    def stats_of(item):
        if item not in stats_cache:
            stats_cache[item] = game.stats(item)
            weapon_cache[item] = game.weapon(item)
        return stats_cache[item], weapon_cache[item]

    pool = [item for item in game.sparse if pre_raid(game, where, guide_items, item)]
    pvp_pool = [item for item in game.sparse if gear(game, item) and is_pvp(game, where, item)]
    pool_set = set(pool)
    raid_pool = [item for item in game.sparse if raid_loot(game, where, tiers_known, item) and item not in pool_set]
    results, missing, material_notes, wh_notes = {}, {}, [], collections.OrderedDict()
    raid_missing = {}   # item -> (page slot, source words): in a raid set of Wowhead's, not in the client's data yet
    picks = {}
    for key, cls, name, role, weights, reason in SPECS:
        guide = guides[key]
        lists = {slot: {"best": [], "alt": [], "more": [], "ranked": [], "pvp": [], "wh": collections.OrderedDict(),
                        "rwh": collections.OrderedDict()} for slot in SLOTS}
        for row in guide["rows"]:
            item = row["item"]
            target = {"P": "best", "A": "alt"}.get(row["kind"], "more")
            if item not in game.sparse:
                # not in the client's data yet (the server sends an item's row once someone near has seen it): placed
                # by the guide's slot word, checked by nothing else; the page asks the game for it
                slot = next((s for word, s in GUIDE_SLOT if word in row["slot"].lower()), None)
                if not slot:
                    raise SystemExit("%s: no slot for item %d, which is not in the game's data yet" % (key, item))
                missing[item] = (slot, row["source"])
                if item not in lists[slot][target]:
                    lists[slot][target].append(item)
                continue
            if not usable(game, cls, item):
                raise SystemExit("%s: the guide lists %s (%d), which a %s cannot use by Dawnwatch's tables" % (
                    key, game.name(item), item, CLASS_NAMES[cls]))
            slots = page_slots(game, cls, item, row["slot"])
            if not slots:
                raise SystemExit("%s: no page slot for %s (%d)" % (key, game.name(item), item))
            hand_held = slots[0] in ("MAINHAND", "OFFHAND", "TWOHAND", "RANGED")
            for word, slot in GUIDE_SLOT:
                if not hand_held and word in row["slot"].lower() and slot not in slots:
                    raise SystemExit("%s: the guide puts %s (%d) in %s, the game in %s" % (key, game.name(item), item, row["slot"], slots))
            if int(game.sparse[item]["ItemLevel"]) > 80:
                raise SystemExit("%s: %s is above pre-raid item levels" % (key, game.name(item)))
            kinds = {k for k, _ in where.get(item, [])}
            if kinds and kinds <= {"raid"}:
                raise SystemExit("%s: %s comes only from a raid by AtlasLoot" % (key, game.name(item)))
            if kinds and kinds <= {"raid", "raidmat"}:
                text = "%s (%d), in the %s guide (%s): %s" % (game.name(item), item, key, row["source"],
                                                             [t for k, t in where[item] if k == "raidmat"][0])
                if text not in material_notes:
                    material_notes.append(text)
            for slot in slots[:1]:
                if item not in lists[slot][target]:
                    lists[slot][target].append(item)
                if row["suffix"]:
                    lists[slot].setdefault("suffix", {}).setdefault(item, row["suffix"])
        last_wh = None
        for row in wowhead.get(key, {}).get("rows", []):
            # Wowhead's lists get the same checks as Method's; the tool stops on any that fails
            item, at = row["item"], "%s, Wowhead's line %d" % (key, row["line"])
            if item not in game.sparse:
                raise SystemExit("%s: %d is not in the game's data (not seen yet: place it by its slot)" % (at, item))
            if not usable(game, cls, item):
                raise SystemExit("%s: %s (%d), which a %s cannot use" % (at, game.name(item), item, CLASS_NAMES[cls]))
            slots = page_slots(game, cls, item, row["slot"])
            if not slots:
                raise SystemExit("%s: no page slot for %s (%d)" % (at, game.name(item), item))
            hand_held = slots[0] in ("MAINHAND", "OFFHAND", "TWOHAND", "RANGED")
            wrong = [slot for word, slot in GUIDE_SLOT if not hand_held and word in row["slot"].lower() and slot not in slots]
            if wrong and row["with"] and last_wh:
                # "Ironfeather Shoulders (with Ironfeather Breastplate)": the second item is worn with the first, a
                # note on it, and has its own place in its own slot's table
                group, index = last_wh
                main, code, note = group[index]
                group[index] = (main, code, "; ".join(x for x in (note, "with " + game.name(item)) if x))
                continue
            if wrong:
                raise SystemExit("%s: %s (%d) under %s, the game puts it in %s" % (at, game.name(item), item, row["slot"], slots))
            if int(game.sparse[item]["ItemLevel"]) > 80:
                raise SystemExit("%s: %s is above pre-raid item levels" % (at, game.name(item)))
            kinds = {k for k, _ in where.get(item, [])}
            if kinds and kinds <= {"raid", "raidmat"}:
                wh_notes.setdefault(item, []).append(key) if key not in wh_notes.get(item, []) else None
            group = lists[slots[0]]["wh"].setdefault(row["variant"], [])
            if all(entry[0] != item for entry in group):
                group.append((item, row["code"], row["note"]))
                last_wh = (group, len(group) - 1)
        # Wowhead's raid sets (0.39.2): each set's items in their page slots, the set's name its variant; the same checks
        # as the guides' lists but the item level (raid loot is what they are for); the tool stops on any that fails
        for wset in wowhead_raid.get(key, {}).get("sets", []):
            at = "%s, Wowhead's raid set %r (line %d)" % (key, wset["name"], wset["line"])
            for doll, items in wset["cells"]:
                for item in items:
                    if item not in game.sparse:
                        # not in the client's data yet: placed by the set's slot (never a weapon's: those have kinds)
                        places = DOLL_SLOTS[doll]
                        if len(places) != 1 or doll in (16, 17, 18):
                            raise SystemExit("%s: %d is not in the game's data, in a hand's slot" % (at, item))
                        slot = next(iter(places))
                        raid_missing[item] = (slot, "Not in the client's data yet (in Wowhead's raid sets)")
                    else:
                        if not usable(game, cls, item):
                            raise SystemExit("%s: %s (%d), which a %s cannot use" % (at, game.name(item), item, CLASS_NAMES[cls]))
                        fits = [s for s in page_slots(game, cls, item, "off hand" if doll == 17 else "") if s in DOLL_SLOTS[doll]]
                        if not fits:
                            raise SystemExit("%s: %s (%d) in the doll's slot %d, the game puts it in %s" % (
                                at, game.name(item), item, doll, page_slots(game, cls, item)))
                        slot = fits[0]
                    group = lists[slot]["rwh"].setdefault(wset["name"], [])
                    if all(entry[0] != item for entry in group):
                        group.append((item, "B", ""))
        for slot in SLOTS:
            listed = set(lists[slot]["best"]) | set(lists[slot]["alt"])
            listed |= {entry[0] for group in lists[slot]["wh"].values() for entry in group}
            candidates = []
            for item in pool:
                if not usable(game, cls, item) or slot not in page_slots(game, cls, item):
                    continue
                if game.random(item):
                    continue        # its stats are the suffix's: no score (a guide's pick still shows, unscored)
                stats, weapon = stats_of(item)
                value = score(weights, stats, weapon, slot, role)
                if value > 0 or item in listed:
                    candidates.append((value, item))
            candidates.sort(key=lambda pair: (-pair[0], pair[1]))
            if slot in PAIRED:
                candidates = worn_together(game, candidates)
            top = candidates[0][0] if candidates and candidates[0][0] > 0 else 1
            scored = {item: max(0, round(100 * value / top)) for value, item in candidates}
            lists[slot]["scores"] = scored
            lists[slot]["ranked"] = [item for _, item in candidates][:RANKED_KEEP]    # picks included
            # with the raids: the same, WoW Forever's raid loot and tier 1 added, scored against the best of all
            raid = [pair for pair in candidates if pair[0] > 0]
            for item in raid_pool:
                if not usable(game, cls, item) or slot not in page_slots(game, cls, item) or game.random(item):
                    continue
                stats, weapon = stats_of(item)
                value = score(weights, stats, weapon, slot, role)
                if value > 0:
                    raid.append((value, item))
            raid.sort(key=lambda pair: (-pair[0], pair[1]))
            if slot in PAIRED:
                raid = worn_together(game, raid)
            raid_top = raid[0][0] if raid and raid[0][0] > 0 else 1
            lists[slot]["raid_scores"] = {item: max(0, round(100 * value / raid_top)) for value, item in raid}
            for rows in lists[slot]["rwh"].values():     # Wowhead's raid sets' items, scored against the same best
                for item, _, _ in rows:
                    if item in game.sparse and item not in lists[slot]["raid_scores"] and not game.random(item):
                        stats, weapon = stats_of(item)
                        lists[slot]["raid_scores"][item] = max(0, round(100 * score(weights, stats, weapon, slot, role) / raid_top))
            lists[slot]["raid"] = [item for _, item in raid][:RANKED_KEEP]
            lists[slot]["pool"] = {"pre": [item for value, item in candidates if value > 0], "raid": [item for _, item in raid]}
            pvp = []
            for item in pvp_pool:
                if usable(game, cls, item) and slot in page_slots(game, cls, item) and not game.random(item):
                    stats, weapon = stats_of(item)
                    value = score(weights, stats, weapon, slot, role)
                    if value > 0:
                        pvp.append((value, item))
            pvp.sort(key=lambda pair: (-pair[0], pair[1]))
            lists[slot]["pvp"] = [item for _, item in pvp[:PVP_TOP]]
            for value, item in pvp[:PVP_TOP]:
                scored[item] = max(0, round(100 * value / top))
        results[key] = lists
        picks[key] = race_picks(game, cls, role, weights, lists, race_info, side_of, stats_of)

    sets = item_sets(game, where, tiers)
    return types.SimpleNamespace(
        unplaced=sum(1 for i in game.sparse if gear(game, i) and not where.get(i) and i not in tiers
                     and i not in game.before_raids()),
        tiers=tiers, tiers_known=tiers_known, races=race_info, bosses=bosses, extra=extra, side_of=side_of, raid_pool=raid_pool, picks=picks,
        game=game, where=where, source_counts=source_counts, guides=guides, problems=problems, pool=pool,
        pvp_pool=pvp_pool, results=results, sets=sets, stats_of=stats_of, guide_sources=guide_sources, root=root,
        missing=missing, tooltips=tooltips, set_checks=set_checks, material_notes=material_notes, wowhead=wowhead,
        wh_notes=wh_notes, wowhead_raid=wowhead_raid, raid_missing=raid_missing)


def race_picks(game, cls, role, weights, lists, race_info, side_of, stats_of):
    """Dawnwatch's picks on the doll for each race that may be this class, before the raids ("pre") and with them
    ("raid"), for a two-hander ("two") and for one-handers ("one") where the spec has both: the race's racials in the
    weights, the hit the guide aims for less the race's own, items of the other faction left out. Identical sets are
    kept once: {phase: {"sets": [(item per doll slot, 0: none)], "races": {race: {config: set number}}}}."""
    configs = [c for c, slot in (("two", "TWOHAND"), ("one", "MAINHAND")) if lists[slot]["ranked"]]
    target = HIT_TARGET.get(role, 0)
    hit_weight = weights.get("hit", 0) if target else 0
    spell_hit = role in ("caster", "healer")
    out = {}
    for phase in ("pre", "raid"):
        sets, numbers, races = [], {}, {}
        for race, racial in race_info.items():
            if cls not in racial["classes"]:
                continue
            w = race_weights(weights, racial, cls)
            w.pop("hit", None)
            aim = max(0.0, target - racial["hit"]["spell" if spell_hit else "attack"]) if target else 0.0
            candidates_of = {}
            for config in configs:
                slots = [doll for doll, _ in DOLL if not (config == "two" and doll == 17)]
                candidates = {}
                for doll, data_slot in DOLL:
                    if doll not in slots:
                        continue
                    slot = "TWOHAND" if doll == 16 and config == "two" else data_slot
                    if slot not in candidates_of:
                        rows = []
                        for item in lists[slot]["pool"][phase]:
                            side = side_of(item)
                            if side and side != racial["side"]:
                                continue
                            stats, weapon = stats_of(item)
                            hit = merged(stats, role).get("hit", 0) if hit_weight else 0
                            rows.append((item, score(w, stats, weapon, slot, role), hit))
                        by_all = sorted(rows, key=lambda r: (-(r[1] + hit_weight * min(r[2], aim)), r[0]))[:PICK_CANDIDATES]
                        by_value = sorted(rows, key=lambda r: (-r[1], r[0]))[:15]
                        candidates_of[slot] = by_all + [r for r in by_value if r not in by_all]
                    candidates[doll] = candidates_of[slot]
                chosen = assemble(slots, candidates, hit_weight, aim, game.limit_of)
                row = tuple(chosen.get(doll, 0) for doll, _ in DOLL)
                if row not in numbers:
                    sets.append(row)
                    numbers[row] = len(sets)
                races.setdefault(race, {})[config] = numbers[row]
        out[phase] = {"sets": sets, "races": races}
    return out


# ---------------------------------------------------------------------------------------------------------------
# Writing
# ---------------------------------------------------------------------------------------------------------------

def lua_text(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def source_text(S, item):
    """Where an item comes from, in a few words: AtlasLoot's lists first, then the guide's own words."""
    if item in S.tiers:
        token = S.tiers[item]
        drops = [text for kind, text in S.where.get(token, []) if kind == "fraid"]
        if not drops:
            return "Tier 1: %s; no boss is confirmed to drop it yet" % S.game.name(token)
        return "Tier 1: %s, from %s" % (S.game.name(token), "; ".join(drops[:2]))
    texts = []
    for kind, text in S.where.get(item, []):
        if kind != "raid" and text not in texts:
            texts.append(text)
    if texts:
        return "; ".join(texts[:2])
    if item in S.game.sparse and S.game.sparse[item]["Display_lang"].startswith("Premier "):
        return "WoW Forever PvP reward"
    if item in S.guide_sources:
        return S.guide_sources[item] + " (Method)"
    return "WoW Forever item: not in AtlasLoot yet"


def spec_slot(S, cls, row):
    """The page slot a guide line's item goes in."""
    item = row["item"]
    if item in S.missing:
        return S.missing[item][0]
    return page_slots(S.game, cls, item, row["slot"])[0]


def write_lua(S):
    game, used = S.game, set()
    source_list, source_index = [], {}

    def source_number(item):
        if item in S.missing:
            text = S.missing[item][1] + " (Method)"
        elif item in S.raid_missing:
            text = S.raid_missing[item][1]
        else:
            text = source_text(S, item)
        if text not in source_index:
            source_index[text] = len(source_list) + 1
            source_list.append(text)
        return source_index[text]

    def ids(items):
        used.update(items)
        return "{ %s }" % ", ".join(str(i) for i in items)

    def scored(items, scores):
        used.update(items)
        return "{ %s }" % ", ".join("%d, %d" % (i, scores.get(i, 0)) for i in items)

    def ranks(rows):
        used.update(row[0] for row in rows)
        return "{ %s }" % ", ".join("%d, %s" % (item, lua_text(code)) for item, code, _ in rows)

    def notes(rows):
        return "{ %s }" % ", ".join("[%d] = %s" % (item, lua_text(note)) for item, _, note in rows if note)

    lines = [
        "-- Dawnwatch: the Gear Guide's data. Written by tools\\dawnwatch_gear.py: do not edit by hand, run the tool again.",
        "-- Items, stats and sets: the game's own tables (build 1.60.1.%d, with WoW Forever's hotfixes). Where an item" % BUILD,
        "-- comes from: AtlasLoot's lists (GPL v2), read as data. Pre-raid picks: Method.gg's and Wowhead's WoW Forever guides;",
        "-- raid sets: Wowhead's WoW Forever guides.",
        "-- Scores: Dawnwatch's own weights (docs\\dawnwatch-gear-data.md), 100 = the best that spec can get in that slot.",
        "local ADDON, ns = ...",
        "",
        "-- handed to Dawnwatch, which takes it into its own data and clears this global as soon as this addon has loaded",
        "DawnwatchData = DawnwatchData or {}",
        "DawnwatchData.GEARGUIDE = {",
        "\tBUILD = %s," % lua_text("1.60.1.%d" % BUILD),
        "\tMADE = %s," % lua_text(MADE),
        "\tSLOTS = { %s }," % ", ".join(lua_text(s) for s in SLOTS),
        "\t-- the classes that wear a one-hander in the off hand ; how many of each slot's best by score `ranked` keeps",
        "\tDUAL_WIELD = { %s }," % ", ".join("%s = true" % CLASSES[c] for c in sorted(DUAL_WIELD)),
        "\tKEPT = %d," % RANKED_KEEP,
        "\tSPECS = {",
    ]
    for key, cls, name, role, weights, reason in SPECS:
        g, w = S.guides[key], S.wowhead.get(key)
        parts = ["key = %s" % lua_text(key), "class = %s" % lua_text(CLASSES[cls]), "name = %s" % lua_text(name),
                 "role = %s" % lua_text(role)]
        if not g.get("none"):
            parts.append("guide = %s" % lua_text("Method.gg, %s, %s" % (g["author"], g["updated"])))
            parts.append("url = %s" % lua_text("https://www.method.gg/wow-forever/class-guides/%s/bis-gear-and-stats" % key))
        if HIT_TARGET.get(role):
            parts.append("hit = %d" % HIT_TARGET[role])
        if w:
            parts.append("wowhead = %s" % lua_text(", ".join(x for x in ("Wowhead", w["author"], w["updated"]) if x)))
            parts.append("whurl = %s" % lua_text("https://www.wowhead.com/forever/guide/classes/" + w["path"]))
            if w["variants"]:
                parts.append("whVariants = { %s }" % ", ".join(lua_text(v) for v in w["variants"]))
        r = S.wowhead_raid.get(key)
        if r and r["sets"]:
            parts.append("whRaid = %s" % lua_text(", ".join(x for x in ("Wowhead", r["author"], r["updated"]) if x)))
            parts.append("whRaidSets = { %s }" % ", ".join(lua_text(st["name"]) for st in r["sets"]))
        lines.append("\t\t{ %s }," % ", ".join(parts))
    lines.append("\t},")
    lines.append("\t-- [spec] = { [slot] = { best = Method's picks, alt = its alternatives, wh = { item, rank, ... } Wowhead's")
    lines.append("\t-- list (rank B best, R great, G good, O an option), whNote = { [item] = the guide's words }, whv = { [variant]")
    lines.append("\t-- = { item, rank, ... } } and whvNote for the guide's other tabs (whVariants), ranked = { item, score, ... }")
    lines.append("\t-- the best by score, guides' picks included, pvp = { item, score, ... } PvP rewards, score = { [item] =")
    lines.append("\t-- score } for every guide's item but one with a random enchantment, suffix = { [item] = \"of Shadow Wrath\" }")
    lines.append("\t-- the suffix Method names, raid = { item, score, ... } the best by score with WoW Forever's raid loot and tier 1,")
    lines.append("\t-- scored against the best of them all, rwh = { item, rank, ... } the first of Wowhead's raid sets (the spec's")
    lines.append("\t-- whRaidSets), rwhv = { [set] = { item, rank, ... } } its others, rscore = { [item] = score } for their items,")
    lines.append("\t-- against the same best } }")
    lines.append("\tLISTS = {")
    for key, *_ in SPECS:
        lines.append("\t\t[%s] = {" % lua_text(key))
        for slot in SLOTS:
            entry = S.results[key][slot]
            if not (entry["best"] or entry["alt"] or entry["ranked"] or entry["pvp"] or entry["wh"] or entry["raid"] or entry["rwh"]):
                continue
            parts = []
            for field in ("best", "alt"):
                if entry[field]:
                    parts.append("%s = %s" % (field, ids(entry[field])))
            wh_items = []
            if entry["wh"]:
                main, others = wh_main(entry["wh"])
                parts.append("wh = %s" % ranks(entry["wh"][main]))
                if any(row[2] for row in entry["wh"][main]):
                    parts.append("whNote = %s" % notes(entry["wh"][main]))
                if others:
                    parts.append("whv = { %s }" % ", ".join("[%s] = %s" % (lua_text(v), ranks(rows)) for v, rows in others))
                    noted = [(v, rows) for v, rows in others if any(row[2] for row in rows)]
                    if noted:
                        parts.append("whvNote = { %s }" % ", ".join("[%s] = %s" % (lua_text(v), notes(rows)) for v, rows in noted))
                wh_items = [row[0] for rows in entry["wh"].values() for row in rows]
            if entry.get("suffix"):
                parts.append("suffix = { %s }" % ", ".join("[%d] = %s" % (i, lua_text(s)) for i, s in sorted(entry["suffix"].items())))
            parts.append("ranked = %s" % scored(entry["ranked"], entry["scores"]))
            if entry["pvp"]:
                parts.append("pvp = %s" % scored(entry["pvp"], entry["scores"]))
            if entry["raid"]:
                parts.append("raid = %s" % scored(entry["raid"], entry["raid_scores"]))
            if entry["rwh"]:
                first = S.wowhead_raid[key]["sets"][0]["name"]
                if entry["rwh"].get(first):
                    parts.append("rwh = %s" % ranks(entry["rwh"][first]))
                others = [(v, rows) for v, rows in entry["rwh"].items() if v != first]
                if others:
                    parts.append("rwhv = { %s }" % ", ".join("[%s] = %s" % (lua_text(v), ranks(rows)) for v, rows in others))
                rknown = []
                for rows in entry["rwh"].values():
                    for i, _, _ in rows:
                        if i in entry["raid_scores"] and i not in rknown:
                            rknown.append(i)
                if rknown:
                    parts.append("rscore = { %s }" % ", ".join("[%d] = %d" % (i, entry["raid_scores"][i]) for i in rknown))
            known = []
            for i in entry["best"] + entry["alt"] + wh_items:
                if i in entry["scores"] and i not in known:
                    known.append(i)
            if known:
                parts.append("score = { %s }" % ", ".join("[%d] = %d" % (i, entry["scores"][i]) for i in known))
            lines.append("\t\t\t%s = { %s }," % (slot, ", ".join(parts)))
        lines.append("\t\t},")
    lines.append("\t},")
    lines.append("\t-- [spec] = { { title = a guide's further table, [slot] = { items, best first } }, ... }")
    lines.append("\tTABLES = {")
    for key, cls, *_ in SPECS:
        tables = collections.OrderedDict()
        for row in S.guides[key]["rows"]:
            if row["kind"] in ("X", "K"):
                tables.setdefault(row["heading"], collections.OrderedDict()).setdefault(spec_slot(S, cls, row), []).append(row["item"])
        if not tables:
            continue
        lines.append("\t\t[%s] = {" % lua_text(key))
        for title, slots in tables.items():
            lines.append("\t\t\t{ title = %s, %s }," % (lua_text(title), ", ".join("%s = %s" % (s, ids(items)) for s, items in slots.items())))
        lines.append("\t\t},")
    lines.append("\t},")
    lines.append("\t-- [spec] = { pre = before the raids, raid = with them : { sets = { { item per doll slot (1 head, 2 neck, 3 shoulder,")
    lines.append("\t-- 15 back, 5 chest, 9 wrist, 10 hands, 6 waist, 7 legs, 8 feet, 11 12 rings, 13 14 trinkets, 16 main hand or two-hand,")
    lines.append("\t-- 17 off hand, 18 ranged ; 0 none) }, ... }, races = { [race] = { two = set number, one = set number } } } } :")
    lines.append("\t-- Dawnwatch's picks for each race (its racials counted, hit up to the spec's aim, the other faction's items left out)")
    lines.append("\tPICKS = {")
    for key, *_ in SPECS:
        lines.append("\t\t[%s] = {" % lua_text(key))
        for phase in ("pre", "raid"):
            entry = S.picks[key][phase]
            for row in entry["sets"]:
                used.update(i for i in row if i)
            order = [doll for doll, _ in DOLL]
            sets = ", ".join("{ %s }" % ", ".join("[%d] = %d" % (doll, item) for doll, item in zip(order, row) if item)
                             for row in entry["sets"])
            races = ", ".join("[%d] = { %s }" % (race, ", ".join("%s = %d" % (c, n) for c, n in sorted(configs.items())))
                              for race, configs in sorted(entry["races"].items()))
            lines.append("\t\t\t%s = { sets = { %s }, races = { %s } }," % (phase, sets, races))
        lines.append("\t\t},")
    lines.append("\t},")
    lines.append("\t-- [race] = { name, file (UnitRace's second answer), side, classes, racials = { { spell, its words, what the")
    lines.append("\t-- picks count of it (\"\": nothing: the same for every item) }, ... } } : WoW Forever's races and passive racials")
    lines.append("\tRACES = {")
    for race, r in S.races.items():
        racial_lines = ", ".join("{ %s, %s, %s }" % (lua_text(n), lua_text(t), lua_text(c)) for n, t, c in r["lines"])
        lines.append("\t\t[%d] = { name = %s, file = %s, side = %s, classes = { %s }, racials = { %s } }," % (
            race, lua_text(r["name"]), lua_text(r["file"]), lua_text(r["side"]),
            ", ".join("%s = true" % CLASSES[c] for c in r["classes"]), racial_lines))
    lines.append("\t},")
    lines.append("\t-- WoW Forever's raids and their bosses, with how many items AtlasLoot lists for each (0: no loot confirmed yet)")
    lines.append("\tRAIDS = {")
    for key, bosses in S.bosses.items():
        lines.append("\t\t{ name = %s, bosses = { %s } }," % (lua_text(FOREVER_RAIDS[key]),
                                                             ", ".join("{ %s, %d }" % (lua_text(n), c) for n, c in bosses)))
    lines.append("\t},")
    lines.append("\t-- kind = tier1 (raid tokens), dungeon1 (tier 0), dungeon2 (tier 0.5), pvp, crafted, other; classes = the game's")
    lines.append("\t-- class bits (0: any)")
    lines.append("\tSETS = {")
    for s in S.sets:
        if s["kind"] == "raid":
            continue
        bonuses = ", ".join("{ %d, %s }" % (t, lua_text(text)) for t, text in s["bonuses"])
        lines.append("\t\t{ id = %d, name = %s, kind = %s, classes = %d, items = %s, bonuses = { %s } }," % (
            s["id"], lua_text(s["name"]), lua_text(s["kind"]), s["classes"], ids(s["items"]), bonuses))
    lines.append("\t},")
    lines.append("\t-- [item] = { slot, item level, quality, where from (SOURCES), 1 if its stats come from a random enchantment else 0,")
    lines.append("\t-- the classes that can wear it (bits as the game's AllowableClass: 1 warrior, 2 paladin, 4 hunter, 8 rogue, 16 priest,")
    lines.append("\t-- 64 shaman, 128 mage, 256 warlock, 1024 druid; 0: not known) }; item level 0: not in the client's data yet.")
    lines.append("\t-- Every item of the pre-raid, raid and PvP pools is here, listed or not, so that the page finds any of them by name.")
    lines.append("\t-- Then the side that alone may have it (1 Alliance, 2 Horde, 0 both) and its version for the other side (0: none).")
    lines.append("\tITEMS = {")
    used.update(S.pool)
    used.update(S.pvp_pool)
    used.update(S.raid_pool)
    # the other side's version of an item : the game's own link, else an item of the other side with the same name
    # and slot (the battlegrounds' Ironbark Staff, 20069 and 20220, are not linked)
    by_name = collections.defaultdict(list)
    for item in used:
        if item in game.sparse and S.side_of(item):
            row = game.sparse[item]
            by_name[(row["Display_lang"], row["InventoryType"])].append(item)
    twins = {}
    for item in list(used):
        if item not in game.sparse:
            continue
        twin = game.twin(item)
        if not (twin and twin in game.sparse and gear(game, twin)):
            side, row = S.side_of(item), game.sparse[item]
            others = [o for o in by_name.get((row["Display_lang"], row["InventoryType"]), []) if side and S.side_of(o) not in (None, side)]
            twin = others[0] if len(others) == 1 else 0
        if twin:
            twins[item] = twin
            used.add(twin)
    for item in sorted(used):
        if item in S.missing or item in S.raid_missing:
            place = (S.missing.get(item) or S.raid_missing[item])[0]
            lines.append("\t\t[%d] = { %s, 0, 0, %d, 0, 0 }," % (item, lua_text(place), source_number(item)))
            continue
        row = game.sparse[item]
        slot = INV_SLOT.get(int(row["InventoryType"]), "OTHER")
        classes = sum(1 << (cls - 1) for cls in CLASSES if usable(game, cls, item) and page_slots(game, cls, item))
        side = {"Alliance": 1, "Horde": 2}.get(S.side_of(item), 0)
        twin = twins.get(item, 0)
        twin = twin if twin in used and S.side_of(twin) not in (None, S.side_of(item)) else 0
        tail = ", %d, %d" % (side, twin) if side or twin else ""
        lines.append("\t\t[%d] = { %s, %s, %s, %d, %d, %d%s }," % (item, lua_text(slot), row["ItemLevel"], row["OverallQualityID"],
                                                               source_number(item), 1 if game.random(item) else 0, classes, tail))
    lines.append("\t},")
    lines.append("\tSOURCES = {")
    for text in source_list:
        lines.append("\t\t%s," % lua_text(text))
    lines.append("\t},")
    lines.append("}")
    lines.append("")
    return "\n".join(lines), len(used)


STAT_ORDER = ["str", "agi", "sta", "int", "spi", "ap", "feralap", "rap", "crit", "meleecrit", "spellcrit", "hit", "meleehit",
              "spellhit", "haste", "exp", "sp", "spelldmg", "heal", "holy", "fire", "nature", "frost", "shadow", "arcane", "mp5",
              "pen", "def", "dodge", "parry", "block", "blockvalue", "armor", "bonusarmor", "skill", "weapondmg", "res", "allres",
              "hp5", "health", "mana", "situational"]
STAT_LABEL = {"str": "%g Str", "agi": "%g Agi", "sta": "%g Sta", "int": "%g Int", "spi": "%g Spi", "ap": "%g AP",
              "feralap": "%g feral AP", "rap": "%g ranged AP", "crit": "%g%% crit", "meleecrit": "%g%% melee crit",
              "spellcrit": "%g%% spell crit", "hit": "%g%% hit", "meleehit": "%g%% melee hit", "spellhit": "%g%% spell hit",
              "haste": "%g%% haste", "exp": "%g%% expertise", "sp": "%g spell power", "spelldmg": "%g spell damage",
              "heal": "%g healing", "holy": "%g holy damage", "fire": "%g fire damage", "nature": "%g nature damage",
              "frost": "%g frost damage", "shadow": "%g shadow damage", "arcane": "%g arcane damage", "mp5": "%g mp5",
              "pen": "%g spell piercing", "def": "%g defense", "dodge": "%g%% dodge", "parry": "%g%% parry",
              "block": "%g%% block", "blockvalue": "%g block value", "armor": "%g armour", "bonusarmor": "%g bonus armour",
              "skill": "%g weapon skill", "weapondmg": "%g weapon damage", "res": "%g resistance", "allres": "%g all resistances",
              "hp5": "%g hp5", "health": "%g health", "mana": "%g mana", "situational": "%g situational"}


def stat_line(stats, weapon):
    parts = []
    if weapon:
        parts.append("%d-%d / %.1f (%.1f dps)" % (weapon[0], weapon[1], weapon[2], weapon[3]))
    for key in STAT_ORDER:
        value = stats.get(key)
        if value:
            parts.append(STAT_LABEL[key] % round(value, 1))
    for flag, text in (("proc", "a proc"), ("use", "a use"), ("effect", "an effect")):
        if stats.get(flag):
            parts.append(text)
    return ", ".join(parts)


def write_docs(S):
    game = S.game

    def label(item):
        if item in S.missing or item in S.raid_missing:
            return "item %d (not in the client's data yet)" % item
        return "%s (%d)" % (game.name(item), item)

    def with_score(item, entry, method_suffix=True):
        if item in game.sparse and game.random(item):
            suffix = entry.get("suffix", {}).get(item, "") if method_suffix else ""
            return "%s%s [stats vary]" % (label(item), " " + suffix if suffix else "")
        return "%s [%s]" % (label(item), entry["scores"].get(item, "-"))

    def next_best(entry, leave_out, count):
        return [i for i in entry["ranked"] if i not in leave_out][:count]

    def wh_best(entry):
        if not entry["wh"]:
            return []
        main, _ = wh_main(entry["wh"])
        return [(item, note) for item, code, note in entry["wh"][main] if code == "B"]

    base_ids = BASE_IDS["ItemSparse"]
    changed = len(game.hotfixed & base_ids)
    added = len(game.hotfixed - base_ids)
    lines_read = sum(len(g["rows"]) for g in S.guides.values())
    wh_rows = sum(len(g["rows"]) for g in S.wowhead.values())
    wh_dates = sorted((int(g["updated"].split()[2]), MONTHS.index(g["updated"].split()[1]), int(g["updated"].split()[0]))
                      for g in S.wowhead.values())
    doc = []
    add = doc.append
    add("# Dawnwatch gear data (0.26.0, raids, factions and racials since 0.33.0)")
    add("")
    add("Written by `tools\\dawnwatch_gear.py` on %s. Every spec's full lists (top %d, PvP, stats, sources) are in "
        "`docs\\dawnwatch-gear-lists.md`; the data the Gear Guide page reads (0.27.0) is `addons\\Dawnwatch_Data\\GearGuide.lua`." % (MADE, TOP))
    add("")
    add("## What it stands on")
    add("")
    add("- **The game's own item data**, build 1.60.1.%d: %d items in the build's table; WoW Forever's server changed %d of "
        "them and added %d more as hotfixes, read from the client's cache by `tools\\dawnwatch_hotfix.py`. WoW Forever "
        "reworked Classic's items (expertise, one hit stat, new dungeons' loot), so every number here is this game's." % (
            BUILD, len(base_ids), changed, added))
    add("- **Where items come from: AtlasLoot** %s as installed in the client (GPL v2: its lists are read as data, "
        "nothing of it is copied into Dawnwatch). Its lists choose WoW Forever's content as they load, so the tool runs "
        "them as the game does for Forever (Forever's own crafting list, Forever-only bosses), in a closed Lua with no "
        "file or system access. Rows read: %s." % (
            atlasloot_version(S.root), ", ".join("%d %s" % (n, k) for k, n in sorted(S.source_counts.items()))))
    add("- **Recommended pre-raid gear, two guides side by side.** **Method.gg's WoW Forever guides**, all 27 of its "
        "specs (written 9 Nov to 3 Dec 2026), %d lines in `tools\\data\\gear-guides\\method-wowf.txt`. **Wowhead's WoW "
        "Forever guides**, %d specs (Method's 27 and Discipline Priest; updated %d %s to %d %s %d), %d ranked items in "
        "`tools\\data\\gear-guides\\wowhead-wowf.txt`: their pages are drawn by script, so they were read in the user's own "
        "Chrome on 3 December 2026 (item numbers and rank words only). Wowhead's item tooltips are the check below." % (
            lines_read, len(S.wowhead), wh_dates[0][2], MONTHS[wh_dates[0][1]], wh_dates[-1][2], MONTHS[wh_dates[-1][1]],
            wh_dates[-1][0], wh_rows))
    raid_counts = ["%s: %d of %d bosses" % (FOREVER_RAIDS[k], sum(1 for _, c in b if c), len(b)) for k, b in S.bosses.items()]
    with_sets = [(k, r) for k, r in S.wowhead_raid.items() if r["sets"]]
    set_dates = sorted((int(r["updated"].split()[2]), MONTHS.index(r["updated"].split()[1]), int(r["updated"].split()[0]))
                       for _, r in with_sets)
    without = [(k, r) for k, r in S.wowhead_raid.items() if not r["sets"]]
    spec_name = {k: "%s %s" % (n, CLASS_NAMES[c]) for k, c, n, *_ in SPECS}
    wh_raid_summary = "%d of its %d guides had them, %d sets (updated %d %s to %d %s %d)%s" % (
        len(with_sets), len(S.wowhead_raid), sum(len(r["sets"]) for _, r in with_sets), set_dates[0][2],
        MONTHS[set_dates[0][1]], set_dates[-1][2], MONTHS[set_dates[-1][1]], set_dates[-1][0],
        "; %s still listed pre-raid gear" % ", ".join(spec_name[k] for k, _ in without) if without else "")
    unknown = ["%s (%s)" % (n, FOREVER_RAIDS[k]) for k, b in S.bosses.items() for n, c in b if not c]
    add("- **Raids** (0.33.0): WoW Forever's raids opened on 9 December 2026. Their loot is what AtlasLoot %s lists "
        "for them, and since 16 December 2026 %d more drops (%d bosses) that wowtbc.gg's and Method.gg's WoW Forever loot tables "
        "agree on item for item and AtlasLoot does not list with that boss (`tools\\data\\gear-guides\\raid-loot-forever.txt`); "
        "the game's own numbers for each item (the server had sent every one of them to the client's cache; build "
        "1.60.1.71427 of 14 December reworked most raid loot, item levels and stats); "
        "loot is listed for %s. %s, and so do the %d items that no list places and that came with the raids' build "
        "(not in build %d's tables; most are the Barrow Deeps prison wing's, whose loot is only partly known, and "
        "wowtbc.gg's twelve Hyjal items of an unknown boss); they stay out of the pre-raid lists too. **Tier 1**: %d pieces in %d sets, "
        "bought with tokens that drop in those raids (the game's own sets and tokens: a token names its slot and its "
        "classes); %d of them have a token a boss is confirmed to drop, the rest stay out of the lists. The guides' raid lists, checked on 16 December 2026: Method.gg had written "
        "them for 3 of its 27 specs (Discipline and Holy Priest, Restoration Druid; the rest still \"Work In Progress\"), "
        "not in Dawnwatch; **Wowhead's raid sets** were read in the user's own Chrome that day "
        "(`tools\\data\\gear-guides\\wowhead-raid-wowf.txt`, item numbers and the sets' names only): %s. The page "
        "offers each set as a guide beside Dawnwatch's score, which still ranks the raid lists. No pick of Dawnwatch's "
        "puts on more of an equip limit than the game lets a character wear (0.39.2: one of The Watchers' signets, one "
        "crafted tier piece, \"Artisan's Tier\"; 45 of the picks before did)." % (
            atlasloot_version(S.root), len(S.extra), len({(k, b) for k, b, _ in S.extra}), ", ".join(raid_counts),
            ("**No loot confirmed yet** for %s: those bosses' items stay out until a list places them" % ", ".join(unknown))
            if unknown else "Every boss has loot listed; an item no list places stays out", S.unplaced, BEFORE_RAIDS, len(S.tiers),
            sum(1 for st in S.sets if st["kind"] == "tier1"), len(S.tiers_known), wh_raid_summary))
    sided = collections.Counter(S.side_of(i) for i in set(S.pool) | set(S.pvp_pool) | set(S.raid_pool))
    add("- **Factions** (0.33.0): %d items only the Alliance may have and %d only the Horde, by the item's own flags or "
        "races, or because AtlasLoot lists them only in a list's Alliance or Horde part (PvP ranks, battlegrounds' "
        "reputations), or as pieces of a PvP set named for one side's rank (Champion's: the Horde; Lieutenant "
        "Commander's: the Alliance; WoW Forever's own PvP sets carry no side in the game's data). The page shows a player only their side's; a guide's pick for the other side shows as this "
        "side's version where the game links one." % (sided["Alliance"], sided["Horde"]))
    add("- **Racials** (0.33.0): each race's passive racials from the game's tables. What changes the picks: a stat by "
        "percent, health and mana by percent (Stamina, Intellect count that much more), and hit (the race needs that much "
        "less from gear). Crit, haste and dodge by percent, and cooldowns, are the same whatever is worn, so they change "
        "nothing. WoW Forever's races have no weapon skill racials. %s" % "; ".join(
            "%s: %s" % (r["name"] + (" (" + r["side"] + ")" if r["name"] == "Skyborne" else ""),
                        ", ".join(c for _, _, c in r["lines"] if c) or "nothing that changes the picks")
            for r in S.races.values()) + ".")
    add("")
    add("## Checks the data passed (the tool stops on any failure)")
    add("")
    add("**1. The numbers against the game's own tooltips.** Each item below is worked out from the tables (stats, "
        "armour, weapon damage, equip effects) and compared with its WoW Forever tooltip on Wowhead "
        "(`tools\\data\\gear-guides\\wowhead-tooltips.txt`):")
    add("")
    add("| Item | Result |")
    add("|---|---|")
    for item, name, differences, known in S.tooltips:
        add("| %s (%d) | %s |" % (name, item, "matches" if not differences else "matches but for: %s (%s)" % ("; ".join(differences), known)))
    add("")
    add("The set bonuses the same tooltips show (%d bonuses of three sets: Battlegear of Heroism, Warlord's Sanctuary, "
        "Vindicator's Battlegear) match word for word, numbers filled in from the game's spell tables." % len(S.set_checks))
    add("")
    add("Rating to percent at level 60, from the same tooltips and Method: crit 14, hit 10, haste 10, expertise 10, dodge "
        "12, parry 15, block 5.")
    add("")
    add("**2. The guides' items.** All %d lines name an item by number; each number was looked up in the game's data and "
        "its name compared with the guide's. Differences, all explained:" % lines_read)
    add("")
    for p in S.problems:
        add("- " + p)
    for key in S.guides:       # corrections made in the guide file, each with its reason ("N|Method's page links item ...")
        for note in S.guides[key]["notes"]:
            if "links item" in note:
                add("- %s: %s" % (key, note))
    add("")
    add("**3. Each guide pick fits its spec**: a %s can use it (armour and weapon kinds; two WoW Forever changes the guides "
        "show: rogues use one-hand axes, druids polearms), it fits its slot, and AtlasLoot does not place it only in a "
        "raid." % "class")
    add("")
    add("**4. Wowhead's lists**: all %d items are in the game's data, usable by the spec, in the slot the guide puts them "
        "(but for the companions below), "
        "item level 80 or less. Ranks as the guide gives them: BiS, Great, Good, Option; the guide's own words where they "
        "say more (\"BiS against Undead\", \"Offensive BiS\"). Left out of them: a vendor's list, enchants, set summaries "
        "and the guides' summary tabs. Where a guide has tabs (Survival: Melee weaving, Full melee; mages: general and "
        "situational trinkets), each tab is kept. A cell with two items gives both the same rank (the Alliance and the "
        "Horde version, or two rings both best); an item a cell names as worn \"with\" another becomes a note on that "
        "one (Ironfeather Shoulders with Ironfeather Breastplate)." % wh_rows)
    add("")
    if S.wh_notes:
        add("**Wowhead picks AtlasLoot places only in raid content**; the guide's word stands, so they stay:")
        add("")
        for item, keys in S.wh_notes.items():
            add("- %s (%d), Wowhead's %s: AtlasLoot has it only from %s" % (game.name(item), item, ", ".join(keys),
                                                                          "; ".join(sorted({t for _, t in S.where[item]}))))
        add("")
    if S.missing:
        add("**Not in the client's data yet** (the server sends an item's row once someone nearby has seen one): %s. Kept "
            "in the lists by the guide's slot; the page will ask the game for it." % ", ".join(
                "%d (%s)" % (i, ", ".join(sorted({k for k in S.guides if any(r["item"] == i for r in S.guides[k]["rows"])}))) for i in sorted(S.missing)))
        add("")
    if S.material_notes:
        add("**Guide picks made from materials AtlasLoot places only in raids.** Where WoW Forever drops these materials "
            "is unknown (Wowhead's tooltips show no source for Fiery Core, Lava Core, Primal Bat Leather, Bloodvine or "
            "Souldarite); the guide's word stands, so they stay:")
        add("")
        for note in S.material_notes:
            add("- " + note)
        add("")
    unknown = [(k, n) for k, n in game.unknown_stats.items()] + [("aura %d" % k, n) for k, n in game.unknown_auras.items()]
    if unknown:
        add("**Stats the tool cannot name** (left out of scores): %s." % ", ".join("%s (%d)" % pair for pair in unknown))
        add("")
    add("## How the lists are made")
    add("")
    pool_kinds = collections.Counter()
    for item in S.pool:
        kinds = {k for k, _ in S.where.get(item, [])} - {"raid"}
        pool_kinds["placed by AtlasLoot" if kinds else "WoW Forever's own, not in AtlasLoot"] += 1
    add("- **Pre-raid lists**: %d items (%s): uncommon to epic, item level 45 to 80, required level 60 or less, a "
        "guide's pick, or else: no PvP reward, not only raid loot, not crafted only from raid materials, and either placed "
        "by AtlasLoot or one of WoW Forever's own items (sent by its server, or numbered from 200000)." % (
            len(S.pool), ", ".join("%d %s" % (n, k) for k, n in pool_kinds.items())))
    add("- **PvP lists**: %d PvP rewards (a rank on the item, AtlasLoot's rank lists, or WoW Forever's \"Premier\" gear), "
        "a list of their own per slot." % len(S.pvp_pool))
    add("- **Raid lists** (0.33.0): the pre-raid pool with WoW Forever's raid loot (%d items) and tier 1 added, scored "
        "against the best of them all; the page lists the pick and the next %d." % (len(S.raid_pool), RAID_TOP))
    add("- **Dawnwatch's picks on the doll** (0.33.0): per race, before and with the raids: each slot's best by score with "
        "the race's racials, the whole set's hit counted only up to the guide's aim (8% for melee, ranged and tanks, 17% "
        "for casters, by Method.gg; less the race's own hit; hit from talents is not known and not counted), no item "
        "twice, none of the other side.")
    add("- **Score**: each stat times the spec's weight (below), plus the weapon's damage per second where it counts, as a "
        "percent of the best pre-raid item that spec can wear in that slot. **Not counted**: procs, use effects, set "
        "bonuses, class effects (\"reduces the cost of Hamstring\"), bonuses against one creature kind or in some zones, "
        "hit and expertise caps, a shield's own block value. So a guide's pick can score under 100: the guide counts what "
        "the score cannot. Trinkets are mostly procs and uses: trust the guide's order there.")
    add("- **Random enchantments** (\"Master's Hat of Shadow Wrath\"): an item with no stats or effects of its own takes "
        "its stats from the suffix each copy drops with; this build's tables do not say which. Such items get no score "
        "(\"stats vary\"), stay out of the score lists, and show the suffix the guide names (Method's name, Wowhead's "
        "words). %d items of the pre-raid pool are such." % sum(1 for i in S.pool if game.random(i)))
    add("- Hit and crit from a rating count for attacks and spells; an equip effect that says \"melee\" or \"spells\" counts "
        "only for that kind.")
    add("- Who can use what follows the class's armour and weapon skills at level 60; a hunter's ranged slot holds bows, "
        "guns and crossbows only (a thrown weapon cannot fire Auto Shot or the shots).")
    add("")
    add("### Stat weights (Dawnwatch's own, read from each guide's stat priority)")
    add("")
    add("Per point; crit, hit, haste, expertise, dodge, parry and block per 1%; weapon = per point of damage per second "
        "(mh main hand, oh off hand, 2h two-hand, r ranged).")
    add("")
    add("| Spec | Weights | Why |")
    add("|---|---|---|")
    for key, cls, name, role, weights, reason in SPECS:
        add("| %s %s | %s | %s |" % (name, CLASS_NAMES[cls], ", ".join(
            "%s %g" % (k.rstrip("_").replace("weapon_", "weapon "), v) for k, v in weights.items()), reason))
    add("")
    add("## Each spec: the guides' picks and the next five by score")
    add("")
    add("Scores in brackets. Wowhead's column shows its BiS picks (its first tab where it has tabs); its Great, Good and "
        "Option items are in the lists file. \"Next best\" leaves out what either column shows and Method's alternatives.")
    for key, cls, name, role, weights, reason in SPECS:
        g, w = S.guides[key], S.wowhead.get(key)
        add("")
        add("### %s %s (%s)" % (name, CLASS_NAMES[cls], ROLE_NAMES[role]))
        add("")
        if g.get("none"):
            add("Method.gg has no guide for this spec.")
        else:
            add("Method.gg, %s, %s. Their priority: %s" % (g["author"], g["updated"], g["weights"]))
        if w:
            add("")
            add("Wowhead, %s%s.%s" % (w["author"] + ", " if w["author"] else "", w["updated"],
                                      " Tabs: %s." % ", ".join(w["variants"]) if w["variants"] else ""))
        add("")
        add("| Slot | Method's pick | Method's alternatives | Wowhead's BiS | Next best by score |")
        add("|---|---|---|---|---|")
        for slot in SLOTS:
            entry = S.results[key][slot]
            wbest = wh_best(entry)
            if not (entry["best"] or entry["alt"] or wbest):
                continue    # slots the guides leave empty (a two-hand spec's one-hand slots): in the lists file
            best = "<br>".join(with_score(i, entry) for i in entry["best"]) or "-"
            alt = "<br>".join(with_score(i, entry) for i in entry["alt"]) or "-"
            whs = "<br>".join(with_score(i, entry, False) + (" *%s*" % note if note else "") for i, note in wbest) or "-"
            shown = set(entry["best"]) | set(entry["alt"]) | {i for i, _ in wbest}
            more = "<br>".join(with_score(i, entry) for i in next_best(entry, shown, REPORT_TOP)) or "-"
            add("| %s | %s | %s | %s | %s |" % (SLOT_NAMES[slot], best, alt, whs, more))
    add("")
    add("## With the raids: Dawnwatch's picks (0.33.0)")
    add("")
    add("For the first race of each side that may be the class (the page shows the player's own race). Score in "
        "brackets, against the best with the raids.")
    for key, cls, name, role, weights, reason in SPECS:
        entry = S.picks[key]["raid"]
        add("")
        add("### %s %s" % (name, CLASS_NAMES[cls]))
        add("")
        shown = set()
        for race, configs in sorted(entry["races"].items()):
            side = S.races[race]["side"]
            if side in shown:
                continue
            shown.add(side)
            for config, number in sorted(configs.items()):
                row = entry["sets"][number - 1]
                words = []
                for (doll, slot), item in zip(DOLL, row):
                    if not item:
                        continue
                    data_slot = "TWOHAND" if doll == 16 and config == "two" else slot
                    words.append("%s %s [%s]" % (SLOT_NAMES[data_slot], label(item),
                                                S.results[key][data_slot]["raid_scores"].get(item, "-")))
                hit = sum(merged(S.stats_of(i)[0], role).get("hit", 0) for i in row if i)
                add("- %s, %s, %s (hit from gear %.1f%%, aim %s): %s" % (
                    S.races[race]["name"], side, "two-hander" if config == "two" else "one-handers", hit,
                    "%g%%" % HIT_TARGET[role] if HIT_TARGET.get(role) else "none", "; ".join(words)))
        r = S.wowhead_raid.get(key)
        if r and r["sets"]:
            mine = {i for row in entry["sets"] for i in row if i}
            for wset in r["sets"]:
                words, items = [], []
                for slot in SLOTS:
                    for item, _, _ in S.results[key][slot]["rwh"].get(wset["name"], []):
                        items.append(item)
                        words.append("%s %s [%s]" % (SLOT_NAMES[slot], label(item), S.results[key][slot]["raid_scores"].get(item, "-")))
                add("- **Wowhead's %s** (%s, %s): %s. In Dawnwatch's picks for some race: %d of its %d items." % (
                    wset["name"], r["author"], r["updated"], "; ".join(words), sum(1 for i in items if i in mine), len(items)))
        elif r:
            add("- Wowhead: no raid set (%s, %s: %s)." % (r["author"], r["updated"], r["none"]))
    add("")
    add("## Sets")
    add("")
    kinds = collections.Counter(s["kind"] for s in S.sets)
    add("%d sets with pieces of item level 45 or more: %s. Classic's raid sets stay out (not in WoW Forever)." % (
        len(S.sets), ", ".join("%d %s" % (n, k) for k, n in sorted(kinds.items()))))
    add("")
    add("### Tier 1 (WoW Forever's raids, by token)")
    add("")
    for st in S.sets:
        if st["kind"] == "tier1":
            add("- **%s** (%d pieces): %s" % (st["name"], len(st["items"]), "; ".join("(%d) %s" % b for b in st["bonuses"]) or "no bonuses in the data"))
    add("")
    for kind, title in (("dungeon1", "Dungeon set 1 (tier 0)"), ("dungeon2", "Dungeon set 2 (tier 0.5)")):
        add("### " + title)
        add("")
        for s in S.sets:
            if s["kind"] == kind:
                add("- **%s** (%d pieces): %s" % (s["name"], len(s["items"]), "; ".join("(%d) %s" % b for b in s["bonuses"]) or "no bonuses in the data"))
        add("")
    add("WoW Forever's tier 0.5 sets come in a version per role (for druids: Cowl for Balance, Cap for cat, Faceguard for "
        "bear, Headdress for Restoration), all counting towards one set; that is why a set lists more than 8 pieces.")
    add("")
    add("### PvP sets")
    add("")
    for s in S.sets:
        if s["kind"] == "pvp":
            classes = ", ".join(CLASS_NAMES[c] for c in CLASS_NAMES if s["classes"] & (1 << (c - 1))) or "any class"
            add("- %s (%d pieces, %s)" % (s["name"], len(s["items"]), classes))
    add("")
    add("### Crafted and other sets")
    add("")
    for s in S.sets:
        if s["kind"] in ("crafted", "other"):
            add("- %s (%d pieces, %s)" % (s["name"], len(s["items"]), s["kind"]))
    add("")
    add("## Decided (the user, 2026-12-03; 2026-12-11)")
    add("")
    add("1. **The weights**: the user judges them in the game, on the Gear Guide page.")
    add("2. **Zul'Gurub and Ahn'Qiraj items** stay out of the lists (and their factions, Zandalar Tribe and Brood of "
        "Nozdormu) until WoW Forever announces those raids.")
    add("3. **Raid phases**: since 0.33.0 (the user, 2026-12-11: \"we want to have a 'bis' (from the new bosses (confirmed "
        "loot)) and then pre-bis\") the page shows both: BiS with WoW Forever's raids and the pre-raid lists.")
    add("4. **Wowhead's lists** beside Method's: read on 3 December 2026 through the user's own Chrome, where the pages "
        "draw (`tools\\data\\gear-guides\\wowhead-wowf.txt`). The page lets you choose the guide.")
    add("5. **Wowhead's raid sets** (0.39.2, the user, 2026-12-16: \"DO WHAT YOU NEED TO DO IN CHROME\"): read on 16 "
        "December 2026 the same way (`tools\\data\\gear-guides\\wowhead-raid-wowf.txt`). Its per-slot lists stay the "
        "3 December read: since then about half the guides mix raid loot into them, so they no longer say what is best "
        "before the raids (the whole 16 December read is kept in `research-2026-12-16\\wowhead-raw-2026-12-16.txt`).")
    add("")
    add("Credit: Method.gg's and Wowhead's WoW Forever guides and their authors; AtlasLoot (GPL v2), its lists read as "
        "data; Wowhead's WoW Forever tooltips for the checks.")
    add("")

    lists = ["# Dawnwatch gear lists (0.26.0): every spec, every slot", "",
             "Written by `tools\\dawnwatch_gear.py` on %s. Per slot: Method's picks (P), its alternatives (A), the top %d "
             "by Dawnwatch's score that neither guide lists, PvP rewards (PvP), the best %d with the raids (R, its score "
             "against the raid best), then Wowhead's list (W, with its rank: BiS, "
             "Great, Good, Option; each of its tabs) and Wowhead's raid sets (WR, the item's score against the raid best, "
             "the set's name). Score in brackets, then item level, the item's numbers and where it "
             "comes from. Read `docs\\dawnwatch-gear-data.md` first." % (MADE, TOP, RAID_TOP + 1), ""]
    for key, cls, name, role, weights, reason in SPECS:
        lists.append("## %s %s" % (name, CLASS_NAMES[cls]))
        lists.append("")
        tables = collections.OrderedDict()
        for row in S.guides[key]["rows"]:
            if row["kind"] in ("X", "K"):
                tables.setdefault(row["heading"], []).append(row)
        for slot in SLOTS:
            entry = S.results[key][slot]
            if not (entry["best"] or entry["alt"] or entry["ranked"] or entry["pvp"] or entry["wh"] or entry["raid"] or entry["rwh"]):
                continue
            lists.append("**%s**" % SLOT_NAMES[slot])
            lists.append("")
            listed = set(entry["best"]) | set(entry["alt"]) | {row[0] for rows in entry["wh"].values() for row in rows}
            shown = [("P", i, "") for i in entry["best"]] + [("A", i, "") for i in entry["alt"] if i not in entry["best"]]
            shown += [("", i, "") for i in next_best(entry, listed, TOP)]
            shown += [("PvP", i, "") for i in entry["pvp"]]
            shown += [("R", i, "raid %s" % entry["raid_scores"].get(i, "-")) for i in entry["raid"][:RAID_TOP + 1]]
            for variant, rows in entry["wh"].items():
                for item, code, note in rows:
                    words = WH_RANKS[code] + (" (%s)" % note if note else "") + (", " + variant if variant else "")
                    shown.append(("W", item, words))
            for variant, rows in entry["rwh"].items():
                for item, code, note in rows:
                    shown.append(("WR", item, "raid %s, %s" % (entry["raid_scores"].get(item, "-"), variant)))
            for mark, item, words in shown:
                mark = mark + (" " + words if words else "")
                if item in S.missing:
                    lists.append("- %s %s. *%s (Method)*" % (mark, label(item), S.missing[item][1]))
                    continue
                if item in S.raid_missing:
                    lists.append("- %s %s. *%s*" % (mark, label(item), S.raid_missing[item][1]))
                    continue
                stats, weapon = S.stats_of(item)
                lists.append("- %s%s [%s] ilvl %s: %s. *%s*" % (mark + ": " if mark else "", label(item), entry["scores"].get(item, "-"),
                             game.sparse[item]["ItemLevel"], stat_line(stats, weapon), source_text(S, item)))
            lists.append("")
        for title, rows in tables.items():
            lists.append("**The guide's table: %s**" % title)
            lists.append("")
            for row in rows:
                lists.append("- %s %s: %s. *%s*" % (row["slot"], row["order"], label(row["item"]), row["source"] or "no source given"))
            lists.append("")
        for note in S.guides[key]["notes"]:
            lists.append("Note: " + note)
            lists.append("")
    return "\n".join(doc), "\n".join(lists)


def main():
    S = build()
    lua, items = write_lua(S)
    doc, lists = write_docs(S)
    outputs = {OUT_LUA: lua, OUT_DOC: doc, OUT_LISTS: lists}
    if "--check" in sys.argv:
        stale = [p for p, text in outputs.items() if not os.path.exists(p) or io.open(p, encoding="utf-8", newline="").read() != text]
        print("gear data is " + ("OUT OF DATE: " + ", ".join(os.path.basename(p) for p in stale) if stale else "up to date"))
        return 1 if stale else 0
    for path, text in outputs.items():
        io.open(path, "w", encoding="utf-8", newline="\n").write(text)
    print("wrote %s (%d items, %d sets), %s, %s; pre-raid pool %d, raid loot %d (tier 1 %d), PvP pool %d; tooltips %d checked" % (
        os.path.relpath(OUT_LUA, ROOT), items, sum(1 for s in S.sets if s["kind"] != "raid"),
        os.path.relpath(OUT_DOC, ROOT), os.path.relpath(OUT_LISTS, ROOT), len(S.pool), len(S.raid_pool), len(S.tiers_known),
        len(S.pvp_pool), len(S.tooltips)))
    print("tier 1: %d pieces, %d with a confirmed token" % (len(S.tiers), len(S.tiers_known)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
