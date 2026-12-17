# SDD ledger — plan: docs/superpowers/plans/2026-12-16-mtg-dynamic-table.md
Owner approved: work on main and push to main (public repo chrismtz100/tts-mod), native execution, git init, brew lua, linking the folder (keep folder), save mtg-dynamic-table. NOT approved: Steam Cloud uploads, Workshop publish.
Ruling: assets/importer.json is git-ignored — it is rikrassen's code with no licence and the repo is public — cost if wrong: anyone cloning the repo must add the importer themselves.
Ruling: commits use the GitHub no-reply address — public repo, owner's email is private — cost if wrong: none, the account is still credited.
Pre-flight: T3 uses T2 rectOrder/rectSlots — match. T5 uses T2 compute + T1 SURFACE_Y — match. T6 uses T2 seatAt/toLocal/toWorld, T5 Board.sync, T1 hiding method — match. T7 uses T3/T4 rules, T5 onPanelAction — match. T8 uses T4, T6 resize/gameInProgress, T7 setTurn — match. T9 uses T3 addSeat, T6 resize, T7 SeatPanel.update — match. T10 uses T5/T6/T8 — match.
Task 1: Ruling: ring is a coloured root panel with 70 px padding, not borderWidth — TTS caps borderWidth at 32 — cost if wrong: none, checked on screen.
Task 1: Ruling: pasted playmat links are checked with a preview the player confirms, not WebRequest — a request makes the host approve every new website — cost if wrong: a player can press Use on a blank preview and get a blank mat until they pick another.
Task 1: Ruling: importer step tested by calling its service directly and spawning the reply, not through its panel — avoids granting web permission on the owner's behalf — cost if wrong: panel problem surfaces at Task 11.
Task 1: complete (commits 6b5fd32..af9269b, tests: in-game checks → all pass, see findings.md)
Task 2: complete (commits af9269b..e6b7a24, tests: lua tests/run.lua → 14 passed, 0 failed)
Task 3: complete (commits e6b7a24..1b86215, tests: lua tests/run.lua → 51 passed, 0 failed)
Task 4: complete (commits 674ffd9..1b86215, tests: lua tests/run.lua → 51 passed, 0 failed)
Task 5: Ruling: meshes and mats are served from the public GitHub repo (raw.githubusercontent.com), not Steam Cloud — owner already approved the public repo, so no extra upload or approval is needed — cost if wrong: if the repo goes private or is renamed, tables lose their tabletop and mats.
Task 5: Ruling: tabletop is two models (felt and a rim 0.02 inch lower), not one — gives the wooden edge in the mockup — cost if wrong: none seen.
Task 5: Ruling: the mesh test also checks the committed files match the generator.
Task 5: complete (commits 1b86215..27efefd, tests: lua tests/run.lua → 53 passed, 0 failed)
Task 5: Ruling: TTS's generated per-object script folders are git-ignored and tts-project.json is committed with Global only — they change on every load — cost if wrong: none, board.lua recreates the objects.
Task 6: complete (commits 13fe697..c74179d, tests: lua tests/run.lua → 59 passed, 0 failed)
Task 6: Ruling: the new state goes live in the same frame as the move, not after settling — a life change made during the 1-2 s settle would otherwise be lost — cost if wrong: an error after that frame can't roll back (only unlocking and unhiding are left by then).
Task 6: Ruling: every loose object is locked during a move, not only those on moving seats — the tabletop itself is swapped — cost if wrong: none seen.
Task 6: Ruling: resize also waits for cards in flight and takes an optional `before` step (for bagging in Task 10).
Task 7: Ruling: control IDs are name.arg.arg, not name:arg:arg — TTS refuses colons — cost if wrong: none.
Task 7: Ruling: documents validated by setDocument accepting them in the game for 2, 4 and 8 seats plus a screenshot, not tts_ui_authoring_validate — same parser, no huge payload — cost if wrong: an ignored style name would only show as a visual flaw.
Task 7: Ruling: when the current player becomes a spectator in hotseat, TTS's own turn marker sticks and ignores direct sets; left as is, our ring and turn stay right — cost if wrong: the same could happen online; check with real friends in Task 11.
Task 7: complete (commits c74179d..4734eff, tests: lua tests/run.lua → 74 passed, 0 failed)
Task 8: Ruling: settings and life totals have their own files (panels/settings.lua, panels/life.lua) and the settings panel its own object — one object holds one document — cost if wrong: none.
Task 8: Ruling: settings turn to face the host's seat — readable wherever the host sits — cost if wrong: none.
Task 8: Ruling: clock drift checked over about 70 s plus a pause, not five minutes — the clock adds real elapsed time, so error cannot build up — cost if wrong: none expected.
Task 8: complete (commits 4734eff..57d12a4, tests: lua tests/run.lua → 82 passed, 0 failed)
Task 9: Ruling: the scoreboard collapses by changing which colours may see it, not a per-player property — survives redraws — cost if wrong: all spectators share one setting.
Task 9: Ruling: people TTS seats at a colour without a seat are moved to a free seat, or to spectator — otherwise the host starts at a seat that doesn't exist — cost if wrong: none seen.
Task 9: Ruling: the host answers joiners through an on-screen panel, not TTS's dialog — that dialog never reports "no" — cost if wrong: none.
Task 9: Ruling: two people joining at once is covered by the queue test and a double-click test, not two real clients — hotseat players share one Steam ID — cost if wrong: shows up in Task 11 with friends.
Task 9: complete (commits 57d12a4..efe5852, tests: lua tests/run.lua → 94 passed, 0 failed)
Task 10: Ruling: bags of removed cards sit in the middle of the table, not outside it — there is no floor beyond this table, so a bag outside would fall — cost if wrong: one more thing in the middle until someone moves it.
Task 10: Ruling: loose things that a smaller table would leave behind are brought back onto it — the spec says the middle stays put, but they would have fallen — cost if wrong: none.
Task 10: Ruling: the importer lives only in the save file (and the ignored assets/importer.json) — licence — cost if wrong: a save rebuilt from the repo needs it added by hand.
Task 10: Ruling: cards that appear by themselves on the button rows are lifted onto the mat — that is where the importer drops decks — cost if wrong: a card pasted there jumps up 10 inches.
Task 10: Ruling: every resize first stores a rewind point and blocks others until it ends — cost if wrong: none.
Task 10: Ruling: importing tested by placing a deck where the importer puts it, not by using its panel, which asks the host for web permission — cost if wrong: shows up in Task 11.
Task 10: complete (commits efe5852..732364b, tests: lua tests/run.lua → 103 passed, 0 failed)
Task 10: MISTAKE: commit 732364b pushed rikrassen's importer script (generated by TTS) to the public repo. Removed from the tip in the next commit; still in history. Needs the owner's OK to rewrite history and force-push.
