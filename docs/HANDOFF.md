# Continuing this project on another computer

Written 2026-12-16. To resume with Claude Code, open this folder and say: **"Read docs/HANDOFF.md and continue."**

## Where things stand

The table is built and works on one computer. Tasks 1 to 10 of the [plan](superpowers/plans/2026-12-16-mtg-dynamic-table.md) are done, and Task 11 is done except for playing with a friend. The final code review is done; its fixes are in and were checked in TTS on Windows. `lua tests/run.lua` gives 199 passed, 0 failed.

On 2026-12-17 a second round was finished: choosing a seat, Space, snapping, the command zone, the two settings windows and the fireplace. See its [design](superpowers/specs/2026-12-16-table-comfort-design.md) and [plan](superpowers/plans/2026-12-16-table-comfort.md).

On the same day the table got its own deck importer, for Archidekt links, and stopped using rikrassen's. See its [design](superpowers/specs/2026-12-17-card-importer-design.md) and [plan](superpowers/plans/2026-12-17-card-importer.md).

The night after, the boards got side boards with counters, a dice cannon and a token bag, and the owner's list of 13 changes was built. See its [design](superpowers/specs/2026-12-17-side-boards-design.md), [plan](superpowers/plans/2026-12-17-side-boards.md) and [notes for the owner](NOTES-2026-12-17.md).

On 2026-12-17 the boards were made larger: the console left the middle, the rows below the mat were halved, cards grew by 5% and dice now land in a tray on each side board. See the [design](superpowers/specs/2026-12-17-bigger-boards-design.md).

- [Design](superpowers/specs/2026-12-16-mtg-dynamic-table-design.md): what the table must do, approved by the owner. The mockup is beside it.
- [Findings](superpowers/findings.md): how TTS really behaves, the "Done when" results, and traps. Read it before changing code.
- [README](../README.md): what the table does and how to run the tests.

## Setting up

Everything needed is in this repository.

1. Clone the repository and install Lua (5.5.1 was used on the Mac; on Windows `winget install DEVCOM.Lua` gives 5.4.6, which also works). Python with pillow and numpy is needed only to redraw playmats.
2. In the clone, run:
   ```
   git config user.email "66785488+chrismtz100@users.noreply.github.com"
   git update-index --skip-worktree tts-project.json
   mkdir -p .superpowers/sdd/2026-12-16-mtg-dynamic-table
   cp docs/superpowers/build-log.md .superpowers/sdd/2026-12-16-mtg-dynamic-table/progress.md
   lua tests/run.lua
   ```
   The first keeps a private email out of public commits. The second is needed because TTS rewrites that file on every load. The copy puts the build log where the `superpowers` plugin looks for it.
3. Copy `assets/mtg-dynamic-table.json` into TTS's `Saves` folder. It is the table with two clean seats. Mac: `~/Library/Tabletop Simulator/Saves/`. Windows, usually: `Documents\My Games\Tabletop Simulator\Saves\`.
4. In TTS, load that save and link this folder as its Project Folder. If TTS asks which scripts to keep, choose the **folder's**.
5. Connect Claude to TTS, as described in the next section. Claude needs this for the in-game steps, so it can also be done first.

**Never commit a save that contains a player's Steam name.** Saved panels include the names of people who were seated, so search the file first. Saves from before 2026-12-17 may also hold rikrassen's importer, which has no licence to be shared here.

## Connecting Claude to TTS (MCP)

The server comes with Tabletop Simulator 2.0; there is nothing else to download.

1. Start TTS once. It puts a copy of its command-line tool, and its private connection settings, in a `.tts` folder in your home folder.
2. In TTS, check that **Settings > Other > Tools > AI Assistant Access** is on. It is on by default.
3. Register the server with Claude Code, once per computer.

   Windows PowerShell:
   ```powershell
   claude mcp add --transport stdio --scope user tabletop-simulator -- "$env:USERPROFILE\.tts\tts.exe" mcp
   ```
   Mac or Linux:
   ```sh
   claude mcp add --transport stdio --scope user tabletop-simulator -- "$HOME/.tts/tts" mcp
   ```
4. Restart Claude Code. `claude mcp list` should show `tabletop-simulator` as connected.
5. With TTS running, ask Claude to check the connection. It should call `tts_connection`, then `tts_status`.

If it cannot connect, check that TTS is running and look at step 2 again. Never share or commit `.tts/automation.json`: it holds a private key for controlling the game. The full guide is `README-CLI.md` in the TTS install folder (in Steam: right-click the game, Manage, Browse local files).

The build also used the `superpowers` plugin for Claude Code; install it with `/plugin`. Claude's conversation and memory do not move with the repository.

## What is left

1. **Play with a friend.** Check from their screen: the seat window, joining (also two people about a second apart), setting Space in Game Keys, hidden hands while a Round table resizes, changing a playmat, the ring, the scoreboard and collapsing it, not seeing settings, importing a deck as someone who isn't the host, firing the cannon and using counters as someone who isn't the host, their Steam picture, and whether TTS's own turn marker behaves when the current player leaves.
2. **Decide about the Workshop.** The picture for it is `assets/thumbnail.jpg` (1024 x 1024), which still shows the table before the side boards. Publishing has not been approved. Nothing in the table needs anyone's permission any more.

Also not seen on screen: a spectator's **Choose a seat** button (the script shows it, but screenshots don't work for spectators).

## What the owner has agreed to

Agreed: this public repository, working on and pushing to `main`, Lua, linking the folder, and the save `mtg-dynamic-table`.
Not agreed: Steam Cloud uploads, Workshop publishing.

On 2026-12-16 the history of `main` was rewritten once, with the owner's OK, to remove a copy of the importer's script that had been committed by mistake. A clone made before that should be thrown away and cloned again.

## Working with TTS

- Edit the files here, then Save & Play and wait about 13 seconds. That refreshes scripts only and restarts from the save file. To keep objects or the game state, do a full save of the table.
- After testing, put the save back to two clean seats.
- `MTG` in TTS's Lua console exposes the modules, the live state and `MTG.set(state)`. Buttons can be tested without the mouse by calling `onPanelAction({object, actor, steam, host, id, event, value})`.
- TTS creates folders such as `MTG panel · 1a2b3c/` here. They are ignored and safe to delete while TTS is closed.
- TTS's Lua has no `//`, bitwise operators, `goto` or `unpack`.

| File | Job |
|---|---|
| `Global/global.lua` | Events, button actions, clock tick, choosing seats, save and load |
| `Global/mtg/layout.lua`, `state.lua`, `clocks.lua` | Rules and geometry, no TTS calls |
| `Global/mtg/upgrade.lua` | Where things on the smaller boards of older saves go |
| `Global/mtg/board.lua` | Tabletop, hand zones, panel objects |
| `Global/mtg/mover.lua` | Moves every card when the table changes |
| `Global/mtg/tools.lua` | Draw, untap, commander names, bagging a seat |
| `Global/mtg/importer.lua` | The import itself: web requests, then putting the cards down |
| `Global/mtg/archidekt.lua`, `tokens.lua`, `cards.lua`, `room.lua` | Reading decks and tokens, building cards, finding clear mat. No TTS calls |
| `Global/mtg/dice.lua`, `cannon.lua` | The kinds of dice, and firing and reading them |
| `Global/mtg/marker.lua` | Markers for cards. Each carries its own script |
| `Global/mtg/refill.lua` | Keeps the token bags and the dice chest full |
| `Global/mtg/avatars.lua` | Steam pictures |
| `Global/mtg/mats.lua` | Playmat gallery and links |
| `Global/mtg/view.lua` | Each player's camera, the Space hotkey, the background and the light |
| `Global/mtg/panels/` | What each panel shows |
| `tests/global_test.lua` | Runs the whole Global script against a small stand-in for TTS |

## Decisions made during the build

Each gives the reason and what it costs if wrong.

- assets/importer.json is git-ignored — it is rikrassen's code with no licence and the repo is public — cost if wrong: anyone cloning the repo must add the importer themselves.
- commits use the GitHub no-reply address — public repo, owner's email is private — cost if wrong: none, the account is still credited.
- Task 1: ring is a coloured root panel with 70 px padding, not borderWidth — TTS caps borderWidth at 32 — cost if wrong: none, checked on screen.
- Task 1: pasted playmat links are checked with a preview the player confirms, not WebRequest — a request makes the host approve every new website — cost if wrong: a player can press Use on a blank preview and get a blank mat until they pick another.
- Task 1: importer step tested by calling its service directly and spawning the reply, not through its panel — avoids granting web permission on the owner's behalf — cost if wrong: panel problem surfaces at Task 11.
- Task 5: meshes and mats are served from the public GitHub repo (raw.githubusercontent.com), not Steam Cloud — owner already approved the public repo, so no extra upload or approval is needed — cost if wrong: if the repo goes private or is renamed, tables lose their tabletop and mats.
- Task 5: tabletop is two models (felt and a rim 0.02 inch lower), not one — gives the wooden edge in the mockup — cost if wrong: none seen.
- Task 5: the mesh test also checks the committed files match the generator.
- Task 5: TTS's generated per-object script folders are git-ignored and tts-project.json is committed with Global only — they change on every load — cost if wrong: none, board.lua recreates the objects.
- Task 6: the new state goes live in the same frame as the move, not after settling — a life change made during the 1-2 s settle would otherwise be lost — cost if wrong: an error after that frame can't roll back (only unlocking and unhiding are left by then).
- Task 6: every loose object is locked during a move, not only those on moving seats — the tabletop itself is swapped — cost if wrong: none seen.
- Task 6: resize also waits for cards in flight and takes an optional `before` step (for bagging in Task 10).
- Task 7: control IDs are name.arg.arg, not name:arg:arg — TTS refuses colons — cost if wrong: none.
- Task 7: documents validated by setDocument accepting them in the game for 2, 4 and 8 seats plus a screenshot, not tts_ui_authoring_validate — same parser, no huge payload — cost if wrong: an ignored style name would only show as a visual flaw.
- Task 7: when the current player becomes a spectator in hotseat, TTS's own turn marker sticks and ignores direct sets; left as is, our ring and turn stay right — cost if wrong: the same could happen online; check with real friends in Task 11.
- Task 8: settings and life totals have their own files (panels/settings.lua, panels/life.lua) and the settings panel its own object — one object holds one document — cost if wrong: none.
- Task 8: settings turn to face the host's seat — readable wherever the host sits — cost if wrong: none.
- Task 8: clock drift checked over about 70 s plus a pause, not five minutes — the clock adds real elapsed time, so error cannot build up — cost if wrong: none expected.
- Task 9: the scoreboard collapses by changing which colours may see it, not a per-player property — survives redraws — cost if wrong: all spectators share one setting.
- Task 9: people TTS seats at a colour without a seat are moved to a free seat, or to spectator — otherwise the host starts at a seat that doesn't exist — cost if wrong: none seen.
- Task 9: the host answers joiners through an on-screen panel, not TTS's dialog — that dialog never reports "no" — cost if wrong: none.
- Task 9: two people joining at once is covered by the queue test and a double-click test, not two real clients — hotseat players share one Steam ID — cost if wrong: shows up in Task 11 with friends.
- Task 10: bags of removed cards sit in the middle of the table, not outside it — there is no floor beyond this table, so a bag outside would fall — cost if wrong: one more thing in the middle until someone moves it.
- Task 10: loose things that a smaller table would leave behind are brought back onto it — the spec says the middle stays put, but they would have fallen — cost if wrong: none.
- Task 10: the importer lives only in the save file (and the ignored assets/importer.json) — licence — cost if wrong: a save rebuilt from the repo needs it added by hand.
- Task 10: cards that appear by themselves on the button rows are lifted onto the mat — that is where the importer drops decks — cost if wrong: a card pasted there jumps up 10 inches.
- Task 10: every resize first stores a rewind point and blocks others until it ends — cost if wrong: none.
- Task 10: importing tested by placing a deck where the importer puts it, not by using its panel, which asks the host for web permission — cost if wrong: shows up in Task 11.
