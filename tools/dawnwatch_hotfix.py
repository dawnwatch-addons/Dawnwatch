"""Dawnwatch 0.26.0 : copy this game's item hotfixes out of the client's cache, as tables beside wago.tools' ones.

WoW Forever reworked Classic's items after the client was built: about 8,500 items reach the client as hotfixes the
server sends at login (stats, item levels, new dungeon loot), and are not in the build's own ItemSparse table that
wago.tools serves (tools\\data\\wowf-<build>\\ItemSparse.csv holds the other ~19,400). The client keeps what the server
sent in <client>\\Cache\\ADB\\enUS\\DBCache.bin. This tool reads that file (and never writes to the client's folder) and
writes, for the tables the gear data needs, the rows it holds:

  tools\\data\\wowf-<build>\\hotfix\\<Table>.csv   the same columns as wago.tools' <Table>.csv, plus "HotfixStatus":
                                                 "valid" (the row as the server sent it) or "removed" (the server
                                                 took the record away). Records the server refused (it answered a
                                                 lookup with "no such record") are left out.

The cache's layout (version 9): a 44-byte head ("XFTH", version, build, a 32-byte hash), then entries: "XFTH", push id,
unique id, a hash of the record, the table's hash, the record's id, the data's size, a status (1 valid, 2 removed,
3 refused, 4 not public), then the data when valid: the record's fields in the order of the table's layout for this
build (WoWDBDefs' definitions, copied below), strings as zero-ended text, numbers little-endian at their own size; the
record's id is not in the data; a "relation" field (a parent's id) comes last.

Usage:  python -I tools\\dawnwatch_hotfix.py [--cache <DBCache.bin>] [--check]
        --check : write nothing; say whether the hotfix tables on disk are what this would write.
"""
import csv
import io
import os
import re
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HEAD = 44
ENTRY = 32
STATUS = {1: "valid", 2: "removed", 3: "refused", 4: "not public"}

# Field layouts for build 1.60.1.71139 (WoWDBDefs, definitions\\<Table>.dbd, the LAYOUT whose BUILD line names it):
# "name kind[count]"; kinds: s text, f float, i8/u8/i16/u16/i32/u32 integers; $noninline,id$ is not in the data,
# $noninline,relation$ comes last.
LAYOUTS = {
    "ItemSparse": (0x919BE54E, "$noninline,id$ID i32, Description_lang s, Display3_lang s, Display2_lang s, Display1_lang s, Display_lang s, ExpansionID i32, DmgVariance f, LimitCategory i32, DurationInInventory u32, QualityModifier f, BagFamily u32, StartQuestID i32, LanguageID i32, ItemRange f, StatPercentageOfSocket f[10], StatPercentEditor i32[10], StatModifier_bonusStat i32[10], Stackable i32, MaxCount i32, MinReputation i32, RequiredAbility u32, AllowableRace i32[2], SellPrice u32, BuyPrice u32, VendorStackCount u32, PriceVariance f, PriceRandomValue f, Flags i32[5], OppositeFactionItemID i32, ModifiedCraftingReagentItemID i32, ContentTuningID i32, PlayerLevelToItemLevelCurveID i32, ItemLevelOffsetCurveID i32, ItemLevelOffsetItemLevel i32, ItemSquishEraID i32, ItemNameDescriptionID u16, RequiredTransmogHoliday u16, RequiredHoliday u16, Gem_properties u16, Socket_match_enchantment_ID u16, TotemCategoryID u16, InstanceBound u16, ZoneBound u16[2], ItemSet u16, LockID u16, PageID u16, ItemDelay u16, MinFactionID u16, RequiredSkillRank u16, RequiredSkill u16, ItemLevel u16, AllowableClass i16, ArtifactID u8, SpellWeight u8, SpellWeightCategory u8, SocketType u8[3], SheatheType u8, Material u8, PageMaterialID u8, Bonding u8, DamageType u8, ContainerSlots u8, RequiredPVPMedal u8, RequiredPVPRank i8, RequiredLevel i8, InventoryType i8, OverallQualityID i8, AmmunitionType u8"),
    "Item": (0x50238EC2, "$noninline,id$ID i32, ClassID i32, SubclassID u8, Material u8, InventoryType i8, SheatheType u8, ItemPetFoodID i32, Sound_override_subclassID i8, IconFileDataID i32, ItemGroupSoundsID u32, ContentTuningID i32, ModifiedCraftingReagentItemID i32, AmmunitionType u8, CraftingQualityID i32, ItemSquishEraID i32, RecraftReagentCountPercentage f, OrderSource u8"),
    "ItemEffect": (0x4002A5B1, "$noninline,id$ID i32, LegacySlotIndex u8, TriggerType u8, Charges i16, CoolDownMSec i32, CategoryCoolDownMSec i32, SpellCategoryID u16, SpellID i32, ChrSpecializationID u16, PlayerConditionID i32"),
    "ItemXItemEffect": (0x00CB674F, "$noninline,id$ID i32, ItemEffectID i32, $noninline,relation$ItemID i32"),
    "ItemSet": (0x8E741A98, "$noninline,id$ID i32, Name_lang s, SetFlags i32, RequiredSkill u32, RequiredSkillRank u16, ItemID u32[17]"),
    "ItemSetSpell": (0x8645BB79, "$noninline,id$ID i32, ChrSpecID u16, SpellID u32, TraitSubTreeID u16, Threshold u8, $noninline,relation$ItemSetID i32"),
    "SpellEffect": (0xF04238A5, "$noninline,id$ID i32, EffectAura i16, DifficultyID i16, EffectIndex i32, Effect u32, EffectAmplitude f, EffectAttributes i32, EffectAuraPeriod i32, EffectBonusCoefficient f, EffectChainAmplitude f, EffectChainTargets i32, EffectItemType i32, EffectMechanic i32, EffectPointsPerResource f, EffectPos_facing f, EffectRealPointsPerLevel f, EffectTriggerSpell i32, BonusCoefficientFromAP f, PvpMultiplier f, Coefficient f, Variance f, ResourceCoefficient f, GroupSizeBasePointsCoefficient f, EffectBasePointsF f, ScalingClass i32, Node__Field_12_0_0_63534_001 i32, EffectMiscValue i32[2], EffectRadiusIndex u32[2], EffectSpellClassMask i32[4], ImplicitTarget i16[2], $noninline,relation$SpellID i32"),
    "SpellName": (0x46C66698, "$noninline,id$ID i32, Name_lang s"),
    "SpellReagents": (0xAB66C99F, "$noninline,id$ID i32, SpellID i32, Reagent i32[8], ReagentCount i16[8], ReagentReCraftCount i16[8], ReagentSource u8[8]"),
    "SpellAuraOptions": (0xF42FC065, "$noninline,id$ID i32, DifficultyID i16, CumulativeAura u16, ProcCategoryRecovery i32, ProcChance u8, ProcCharges i32, SpellProcsPerMinuteID u16, ProcTypeMask i32[2], $noninline,relation$SpellID i32"),
    "SpellMisc": (0xC603EE28, "$noninline,id$ID i32, Attributes i32[17], DifficultyID i16, CastingTimeIndex u16, DurationIndex u16, PvPDurationIndex u16, RangeIndex u16, SchoolMask u8, Speed f, LaunchDelay f, MinDuration f, SpellIconFileDataID i32, ActiveIconFileDataID i32, ContentTuningID i32, ShowFutureSpellPlayerConditionID i32, SpellVisualScript i32, ActiveSpellVisualScript i32, $noninline,relation$SpellID i32"),
    "SpellDuration": (0xB423FA7A, "$noninline,id$ID i32, Duration i32, DurationPerLevel i32, MaxDuration i32, DurationPerResource i32"),
    "Spell": (0xE111669E, "$noninline,id$ID i32, NameSubtext_lang s, Description_lang s, AuraDescription_lang s"),
    "SpellItemEnchantment": (0xE05AC589, "$noninline,id$ID i32, Name_lang s, HordeName_lang s, Duration i32, Charges i32, Effect i32[3], EffectPointsMin i32[3], EffectArg u32[3], Flags i32, EffectScalingPoints f[3], ScalingClass i32, ScalingClassRestricted i32, Condition_ID i32, RequiredSkillID i32, RequiredSkillRank i32, MinLevel i32, MaxLevel i32, IconFileDataID i32, ItemLevelMin i32, ItemLevelMax i32, TransmogUseConditionID i32, TransmogCost i32, ItemSquishEraID i32, ItemVisual u16, ItemLevel u16"),
}
NUMBER = {"i8": "<b", "u8": "<B", "i16": "<h", "u16": "<H", "i32": "<i", "u32": "<I", "f": "<f"}


def layout(text):
    fields = []
    for part in text.split(", "):
        match = re.match(r"^(\$([a-z,]+)\$)?(\w+) (\w+)(\[(\d+)\])?$", part)
        if not match:
            raise SystemExit("a layout this tool cannot read: %r" % part)
        flags = (match.group(2) or "").split(",")
        if "id" in flags:
            continue
        fields.append((match.group(3), match.group(4), int(match.group(6) or 0)))
    return fields


def number_text(kind, value):
    # floats as wago.tools writes them: 11 significant digits ("0.60000002384")
    return "%.11g" % value if kind == "f" else str(value)


def decode(table, fields, record, data):
    row, at = {"ID": str(record)}, 0
    for name, kind, count in fields:
        for index in range(count or 1):
            column = "%s_%d" % (name, index) if count else name
            if kind == "s":
                end = data.index(b"\0", at)
                row[column] = data[at:end].decode("utf-8")
                at = end + 1
            else:
                fmt = NUMBER[kind]
                row[column] = number_text(kind, struct.unpack_from(fmt, data, at)[0])
                at += struct.calcsize(fmt)
    if at != len(data):
        raise SystemExit("%s %d: the layout reads %d bytes, the server sent %d" % (table, record, at, len(data)))
    return row


def client_cache():
    config = io.open(os.path.join(ROOT, "wf.config.psd1"), encoding="utf-8").read()
    match = re.search(r"ClientRoot\s*=\s*'([^']+)'", config)
    if not match:
        raise SystemExit("wf.config.psd1 names no ClientRoot")
    return os.path.join(match.group(1), "Cache", "ADB", "enUS", "DBCache.bin")


def read_cache(path):
    blob = open(path, "rb").read()
    if blob[:4] != b"XFTH":
        raise SystemExit("%s is not a hotfix cache" % path)
    version, build = struct.unpack_from("<II", blob, 4)
    if version != 9:
        raise SystemExit("hotfix cache version %d: this tool reads version 9" % version)
    by_hash = {value[0]: name for name, value in LAYOUTS.items()}
    tables = {name: {} for name in LAYOUTS}
    at, counts = HEAD, {}
    while at + ENTRY <= len(blob):
        if blob[at:at + 4] != b"XFTH":
            raise SystemExit("hotfix cache: no entry at byte %d" % at)
        push, unique, _, table, record, size, status = struct.unpack_from("<iIIIIiI", blob, at + 4)
        data = blob[at + ENTRY:at + ENTRY + size] if status == 1 else None
        at += ENTRY + (size if status == 1 else 0)
        name = by_hash.get(table)
        if not name:
            continue
        counts[(name, status)] = counts.get((name, status), 0) + 1
        if status not in (1, 2):
            continue
        tables[name][record] = (push, status, data)
    if at != len(blob):
        raise SystemExit("hotfix cache: %d bytes left over at the end" % (len(blob) - at))
    return build, tables, counts


def build_tables(path):
    build, tables, counts = read_cache(path)
    folder = os.path.join(ROOT, "tools", "data", "wowf-%d" % build)
    if not os.path.isdir(folder):
        raise SystemExit("the cache is for build %d: fetch its tables from wago.tools into %s first" % (build, folder))
    out = {}
    for name in LAYOUTS:
        fields = layout(LAYOUTS[name][1])
        with open(os.path.join(folder, name + ".csv"), encoding="utf-8", newline="") as handle:
            header = next(csv.reader(handle))
        lines = io.StringIO()
        writer = csv.writer(lines, lineterminator="\n")
        writer.writerow(header + ["HotfixStatus"])
        for record in sorted(tables[name]):
            push, status, data = tables[name][record]
            row = decode(name, fields, record, data) if status == 1 else {"ID": str(record)}
            missing = [column for column in row if column not in header]
            if missing:
                raise SystemExit("%s: columns not in wago.tools' table: %s" % (name, ", ".join(missing)))
            writer.writerow([row.get(column, "") for column in header] + [STATUS[status]])
        out[os.path.join(folder, "hotfix", name + ".csv")] = lines.getvalue()
    return build, out, counts


def main():
    args = sys.argv[1:]
    path = args[args.index("--cache") + 1] if "--cache" in args else client_cache()
    build, out, counts = build_tables(path)
    if "--check" in args:
        stale = [p for p, text in out.items() if not os.path.exists(p) or io.open(p, encoding="utf-8", newline="").read() != text]
        print("hotfix tables for build %d are %s" % (build, "OUT OF DATE: " + ", ".join(os.path.basename(p) for p in stale) if stale else "up to date"))
        return 1 if stale else 0
    for p, text in out.items():
        os.makedirs(os.path.dirname(p), exist_ok=True)
        io.open(p, "w", encoding="utf-8", newline="").write(text)
    print("build %d, from %s:" % (build, path))
    for name in LAYOUTS:
        print("  %-22s %6d valid, %4d removed, %6d refused" % (name, counts.get((name, 1), 0), counts.get((name, 2), 0), counts.get((name, 3), 0)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
