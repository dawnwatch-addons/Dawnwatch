# DawnwatchAPI

For authors of other addons. Dawnwatch 0.9.0 and later put one table into the game's global names, `DawnwatchAPI`.
`DawnwatchAPI.version` goes up when something is added; nothing in it is changed or taken away without a new
major version (`DawnwatchAPI.major`, now 1).

It is **read only, plus "open a page"**. Nothing in it sends anything in the player's name, changes Dawnwatch's
settings or writes its data. What a function returns is a copy: changing it changes nothing in Dawnwatch. Every
function is safe to call at any time, and returns nothing or an empty list before Dawnwatch has loaded its data.

```lua
local api = DawnwatchAPI
if api and api.major == 1 then
    -- Dawnwatch is here
end
```

List Dawnwatch in your TOC's `## OptionalDeps` so that it loads before you do.

## Fields

| Field | What it is |
|---|---|
| `major` | 1. A change that breaks callers makes it 2 |
| `version` | 2 (0.31.0 added the loot history). Goes up with every addition |
| `addonVersion` | Dawnwatch's own version, a text such as `"0.9.0"` |

## Functions

| Call | Returns |
|---|---|
| `IsOpen()` | whether Dawnwatch's window is open |
| `Open(page)` | opens the window on a page or section and returns `true`; `false` when there is no such page for this player. Pages: `home muster watch roster news nearby profile chat artisans requests coverage bank bankrequests events loothistory board polls camps officers settings` |
| `GetRallies()` | every backup call Dawnwatch holds, open ones first (see below) |
| `GetReservers(itemID, itemName)` | always an empty list since 0.31.0: soft reserves went with the raid tools (kept so that a caller does not break) |
| `GetLootHistory(who, itemID, since)` | (version 2) the guild's loot history from Gargul, newest first: `{ { item, to, at, raid, offSpec, softReserved, disenchanted }, ... }`; `to` is nil for a disenchanted item. `who` (a whole name), `itemID` and `since` (a `time()`) narrow it; each may be nil |
| `IsOfficer(name)` | whether the game's guild roster makes this guildmate an officer, as Dawnwatch counts officers |
| `HasDawnwatch(name)` | whether this guildmate was heard running Dawnwatch in the last two weeks |
| `RegisterCallback(owner, event, fn)` | see "Callbacks" |
| `UnregisterCallback(owner, event)` | |

A backup call:

```lua
{
    id = "Song Sky:t2k9xa:3",      -- stays the same for the life of the call
    caller = "Song Sky",           -- a character's name as this game writes it: first name and surname, no realm
    state = "open",                -- "open", "secured" or "expired"
    map = 1434, x = 0.52, y = 0.61,-- a uiMapID and a place on it, 0..1, as the game's map functions give them
    place = "Rebel Camp",          -- the subzone, when the caller's game named one
    fallen = false,                -- true when the caller sent it from where they died
    enemy = "Grukk Skullsplitter", -- nil when the caller named nobody
    enemies = 2,                   -- how many, 0 when not said
    created = 1795200000,          -- the realm's clock, in seconds
    updated = 1795200042,
    riders = { "Brann Oakheart" }, -- guildmates who said they ride to help
}
```

## Callbacks

```lua
DawnwatchAPI.RegisterCallback("MyAddon", "Dawnwatch_RallyChanged", function(event, rally)
    if rally.state == "open" and rally.enemy then
        -- a guildmate calls for backup against rally.enemy at rally.map, rally.x, rally.y
    end
end)
```

`owner` is a text or a table and names you: registering again for the same event replaces your earlier function.
`fn` is called as `fn(event, ...)`. If it raises, the error goes to the game's error handler and Dawnwatch
carries on.

| Event | Arguments | When |
|---|---|---|
| `Dawnwatch_RallyChanged` | `rally` | a backup call was opened, updated, answered, secured, or has expired |
| `Dawnwatch_LootChanged` | none | (version 2) the guild's loot history changed |
| `Dawnwatch_ReservedDrop`, `Dawnwatch_ReservesChanged` | | never called since 0.31.0; still accepted by `RegisterCallback` |

## What Dawnwatch uses of other addons

It works the other way round too. Dawnwatch runs the same without any of these; each is used when it is there.
The player can switch each off in Dawnwatch's settings.

| Addon | How | What Dawnwatch does with it |
|---|---|---|
| OpenMap | its public `OpenMapAPI` (major 1): `IsStitched`, `WorldFromMap`, `MapFromWorld`, `ArtTopLevel`, `ShowWorld`, `RegisterCallback`, `RegisterMenuToggle` | Draws its pins over OpenMap's stitched world map, above its art; glides the map to a place the player asks to be shown; adds one switch, "Dawnwatch: calls, camps and guildmates", to OpenMap's menu |
| TrueSpy | no interface for other addons; its saved data is read, never written (`TrueSpyDB.realms[realm].kos` and `.history`, as in TrueSpy 1.5.7) | Marks enemies on the player's kill-on-sight list on the Watch page, in the rally draft, and on the banner of a guildmate's call that names them; shows the wins and losses TrueSpy kept; a button opens TrueSpy's own window |
| KinFolk | no interface for other addons; its saved data is read, never written (`KinFolkDB.guilds["Guild@Realm"].crafters`, as in KinFolk 0.18.21) | Artisans also names the crafters and recipes KinFolk has learned of guildmates, marked "via KinFolk". What is read stays on the player's computer |

To the authors of TrueSpy and KinFolk: reading saved data is brittle, and yours to change at any time. If you
would rather offer a function for it, Dawnwatch will use that instead; and if you would rather it did not read
at all, say so.
