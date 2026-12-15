# Dawnwatch

A guild hub for **WoW Forever** (interface 16001), made by Song and Rig for Crimson Dawn: backup calls with a pin on the
map, roster, guild chat and news, crafting with a recipe plan, the guild bank, events, a loot history from Gargul,
paths and promotions, a gear guide, recruiting, and a watch for enemy players. It talks only to guildmates who also
run it, over the guild's own addon channel.

Players: get it from CurseForge, or unzip a release so that `Dawnwatch` and `Dawnwatch_Data` both sit in
`World of Warcraft\_forever_\Interface\AddOns`. `/dw` opens it. What it does, page by page: `addons/Dawnwatch/README.txt`.

Want to help? Read [CONTRIBUTING.md](CONTRIBUTING.md).

## What is where

| Folder | What it holds |
|---|---|
| `addons/Dawnwatch` | the addon itself (Lua 5.1, no libraries, no XML) |
| `addons/Dawnwatch_Data` | recipes and gear lists, loaded only when those pages open |
| `tests/dawnwatch` | a stand-in for the game client and the scenarios run against it (`run.py`), deliberate breaks the scenarios must catch (`breaks.py`), pictures of pages (`preview.py`) |
| `tools` | the Lua 5.1 syntax check, the zip packer, and the scripts that build the data files and the art |
| `docs` | `dawnwatch.md` (what it is, what the client allows, release notes, in-game checks), `dawnwatch-dev.md` (how the code is put together), `FINDINGS.md` (what this client does and does not do) |

## License

The code is under the MIT license (`addons/Dawnwatch/LICENSE`). The crest is not: all rights reserved
(`addons/Dawnwatch/LICENSE-ART.txt`).
