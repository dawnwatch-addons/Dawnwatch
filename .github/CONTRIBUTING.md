# Helping with Dawnwatch

Thanks for helping. Only Song changes this repository directly. You work in a copy of your own on GitHub (a
fork), and send each change as a pull request: GitHub runs the tests on it, Song reviews it, and Song merges it.

The repository has two branches:

- **`dev`** is where the work comes together. Every pull request goes into `dev`, and your branches start from it.
- **`main`** is what has been released. Only Song moves it, when `dev` is ready to go out.

Working with an AI assistant? It finds the same rules, written for it, in `AGENTS.md` at the top of the
repository (Claude Code reads `CLAUDE.md`, which points there). If yours does not pick it up by itself, tell it to
read `AGENTS.md` first.

For anything bigger than a fix, say on Discord or in an issue what you would like to build before you start, so
two people don't build the same thing and nobody builds something that won't be merged.

## Setting up

1. Accept the invitation to the organization (GitHub emails it, or see github.com/notifications).
2. On this repository's page, click **Fork**. Your fork is private too: only you and the organization see it. If
   you leave the organization, GitHub deletes it, so push anything you want to keep as a pull request.
3. Get your fork onto your PC, and tell Git where the original is:
   ```
   git clone https://github.com/<your name>/Dawnwatch.git
   cd Dawnwatch
   git remote add upstream https://github.com/<the organization>/Dawnwatch.git
   ```
   (GitHub Desktop does this for you: **Code > Open with GitHub Desktop** on your fork.)
4. For the tests, Python 3.13 (64-bit). In the folder you cloned:
   ```
   python -m venv tools\.venv
   tools\.venv\Scripts\python.exe -m pip install --require-hashes -r tools\requirements.txt
   ```
   The hash in `tools\requirements.txt` is for Windows and Python 3.13. On anything else, `pip install lupa==2.8`.
5. Run them: `tools\.venv\Scripts\python.exe -I tests\dawnwatch\run.py --quiet` (about a minute and a half;
   `--only <text>` runs the scenarios whose names hold that text). The last line must say `0 failed`.

## Trying your copy in the game

1. If you got Dawnwatch from the CurseForge app, turn its updates off for Dawnwatch first, or it puts its own copy
   back over yours.
2. Close the game. In `World of Warcraft\_forever_\Interface\AddOns`, move the `Dawnwatch` and `Dawnwatch_Data`
   folders somewhere else (keep them, to go back).
3. Link the folders of your copy in their place, from a Command Prompt:
   ```
   mklink /J "<AddOns>\Dawnwatch" "<your clone>\addons\Dawnwatch"
   mklink /J "<AddOns>\Dawnwatch_Data" "<your clone>\addons\Dawnwatch_Data"
   ```
   Now the game reads your clone directly. A changed file needs a `/reload`; a new file needs the game restarted.

## Making a change

1. Start from the latest of the original, on a branch of your own:
   ```
   git fetch upstream
   git switch -c short-name-for-the-change upstream/dev
   ```
2. Keep one pull request to one thing. Add a scenario for what you built (`tests/dawnwatch/scenarios_*.lua`) and a
   line in `BREAKS` (`tests/dawnwatch/breaks.py`) for each rule it keeps; `breaks.py --only <text>` checks yours
   (the full run takes about an hour, so leave that one to Song).
3. Run the tests, commit, and push to your fork: `git push -u origin short-name-for-the-change`. GitHub then offers
   **Compare & pull request**: open it against the organization's `dev` (GitHub picks it for you), and fill in its
   form, including whether you tried it in game.
4. GitHub runs the tests (the first time, Song may have to allow them to run for you). Song reviews; a change asked
   for is a new commit pushed to the same branch. Once it is right, Song merges it.
5. If `dev` moved on while you worked and GitHub reports a conflict, bring the new work into your branch, settle
   the conflict, run the tests, and push again:
   ```
   git fetch upstream
   git merge upstream/dev
   ```

Song sets version numbers and makes the releases: `main` is moved up to `dev`, GitHub checks it, packs the zip and
puts it on the repository's Releases page, and that goes to CurseForge. Leave `## Version` and `ns.VERSION` as they
are.

## Ground rules

The full list, with how the code is put together, is in `docs/dawnwatch-dev.md`. Read `Features/Board.lua` and
`UI/BoardTab.lua` first: they are the smallest complete feature.

- **Original code and art only.** Other addons (KinFolk, TrueSpy, Gargul, AtlasLoot, any other) are read to learn
  what they do, never copied, not even a few lines.
- **Lua 5.1**, tabs, no libraries, no XML.
- **The player stays in charge.** No chat line, whisper or invitation goes out without the player's own click or key
  press, and nothing pops up in a fight.
- **No real players in the repository.** Tests, docs and pictures use made-up names, never a guildmate's or anyone
  else's, and nothing from your `WTF` folder (saved variables) is ever committed.
- **A new page** needs an `ABOUT` line in `UI/Hub.lua` (the sidebar's tooltips list every page).
- **Say what was not tried in game.** The tests stand in for the client; only the game shows what it really does.
