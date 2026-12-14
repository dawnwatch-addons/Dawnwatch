# Instructions for AI assistants working on Dawnwatch

This file is for AI coding assistants (Claude Code, Codex, Cursor, Copilot and the like) helping someone work on
Dawnwatch, a World of Warcraft addon for the guild Crimson Dawn on WoW Forever. Follow it exactly. The same rules,
written for people, are in `.github/CONTRIBUTING.md`.

The repository holds `addons/Dawnwatch`, `addons/Dawnwatch_Data`, `tests/dawnwatch`, `tools/dawnwatch_*.py`,
`tools/lua51check.py` and `docs/dawnwatch*`. On Song's PC the same folder also holds other addons that are not part of
this repository: these rules are about Dawnwatch only.

## Branches and pull requests

The repository is `dawnwatch-addons/Dawnwatch` on GitHub. It has two branches that stay:

- **`dev`** is the shared work branch and the default branch. Every change goes into `dev` by a pull request.
- **`main`** is what has been released. Only Song (the owner) changes it. Never push to `main`, never open a pull
  request into `main`, never start a branch from `main`.

Rules:

1. **Work in the fork.** In a helper's clone, `origin` is the helper's own fork and `upstream` is
   `dawnwatch-addons/Dawnwatch`. Helpers have read-only access to `upstream`, so a push there fails on purpose. Do not
   try to get around that: push to `origin`.
2. **Start every change from the latest `dev`**, on a new branch with a short name:
   ```
   git fetch upstream
   git switch -c short-name-for-the-change upstream/dev
   ```
3. **One change per branch and per pull request.** Do not mix unrelated fixes.
4. **Open the pull request into `dev` of the organization's repository**, after the checks below pass:
   ```
   git push -u origin short-name-for-the-change
   gh pr create --repo dawnwatch-addons/Dawnwatch --base dev --head <fork owner>:short-name-for-the-change
   ```
   Fill in the pull request template (`.github/pull_request_template.md`) truthfully.
5. **If `dev` moved on and GitHub reports a conflict:** `git fetch upstream`, then `git merge upstream/dev`, settle the
   conflict, run the checks again, and push. Do not rebase or force-push a branch that already has a pull request.
6. **Commit, push and open pull requests only when your person asks.**
7. **Never** merge or approve a pull request, change repository settings, or edit `.github/workflows/`, unless your
   person asked for exactly that and has the rights to do it.

In Song's own checkout, `origin` is `dawnwatch-addons/Dawnwatch` itself, so branches are pushed there. Everything else
above is the same. Releases move `main` up to `dev` (a fast-forward), only when Song asks for a release. The push to
`main` starts `.github/workflows/release.yml`, which checks it, packs the zip and publishes the GitHub Release for the
version in the TOC.

## Checks before every push

Set up the test runtime once, as in step 4 of "Setting up" in `.github/CONTRIBUTING.md` (Python 3.13, a venv in
`tools\.venv`). Then, from the repository root:

```
tools\.venv\Scripts\python.exe -I tools\lua51check.py addons\Dawnwatch addons\Dawnwatch_Data
tools\.venv\Scripts\python.exe -I tests\dawnwatch\run.py --quiet
```

The last line of the second one must say `0 failed`. New behaviour gets a scenario in `tests/dawnwatch/scenarios_*.lua`
and a line in `BREAKS` (`tests/dawnwatch/breaks.py`) for each rule it keeps. Check yours with
`tools\.venv\Scripts\python.exe -I tests\dawnwatch\breaks.py --only <text>`. The full `breaks.py` run takes about an
hour: leave that one to Song.

## Code rules

Read `docs/dawnwatch-dev.md` before writing code: it explains how pages, guild messages, ledgers, windows and tests
fit together. `addons/Dawnwatch/Features/Board.lua` with `addons/Dawnwatch/UI/BoardTab.lua` is the smallest complete
feature. Facts about this game client, with their sources, are in `docs/dawnwatch.md` and `docs/FINDINGS.md`. WoW
Forever is not retail WoW: do not assume an API or behaviour works here without checking those files first.

- **Original code and art only.** Other addons (KinFolk, TrueSpy, Gargul, AtlasLoot, any other) may be read to learn
  what they do. Never copy from them, not even a few lines.
- **Lua 5.1**, tabs for indentation, no libraries, no XML.
- **The player stays in charge.** No chat line, whisper or invitation goes out without the player's own click or key
  press, and nothing pops up in a fight.
- **No real players.** Code, tests, docs and pictures use made-up names, never a guildmate's or anyone else's. Never
  commit anything from a `WTF` or `SavedVariables` folder.
- **A new page** needs an `ABOUT` line in `addons/Dawnwatch/UI/Hub.lua`.
- **Leave version numbers alone**: `## Version` in `addons/Dawnwatch/Dawnwatch.toc` and `ns.VERSION` in
  `addons/Dawnwatch/Core/Config.lua`. Song sets them.
- **Say what was not tried in the game.** The tests stand in for the client; only the game shows what really happens.
  Never claim something works in game unless your person saw it there.
