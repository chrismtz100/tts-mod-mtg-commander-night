# Seats, camera, snapping and settings windows: design

Date: 2026-12-16
Status: approved by the owner on 2026-12-16, built and checked in TTS. The results are in [findings](../findings.md).

This changes the table described in the [first design](2026-12-16-mtg-dynamic-table-design.md). Anything not mentioned here stays as it is. Items marked **[call]** are Claude's choices, not something the owner asked for. Change any of them.

## Why

The owner has played on the table and listed what gets in the way. People can't choose where they sit, Space shows the middle of the table instead of your own board, cards don't settle into their spots, the settings panel is covered by playmats, and rarely used buttons take up room on the board.

## Goals

1. Everyone can choose their seat when the game loads or when they join.
2. Space centers the camera on your own seat, whatever the table's size or shape.
3. Cards and decks snap into the deck, graveyard, exile and commander spots.
4. Table settings open in a popup window that nothing covers.
5. The world background is a fireplace.
6. The partner sits behind the primary commander, with a small button in the command zone to add or remove it.
7. Commander tax is smaller and sits above the command zone.
8. A gear opens a Board Settings popup with the playmat and a new highlight color.

## Non-goals

- Moving seats or swapping two people's boards. Choosing a seat moves the person, not the cards.
- An animated fire, crackling sound or a 3D room.
- Changing what the highlight means. It still appears only on the current player's board.

## It has failed if

- Loading or rewinding takes anyone out of their seat.
- Choosing a seat shows someone else's hand while that person is at the table.
- Snapping hides, flips or untaps a card, or merges the two commanders into a deck.
- An existing save loses cards, life, playmats or commanders.

## Approaches

| Part | Chosen | Not chosen, and why |
|---|---|---|
| Choosing a seat | A popup over the game; you keep your seat until you pick another | Moving everyone to spectator on load: clean, but every load or rewind would unseat the whole table |
| Space | Try to make Space itself work; otherwise a hotkey | TTS's saved camera 0: changes Space without setup, but gives every player the same view |
| Snapping | Snap points on each seat's own panel, so they move with it | Snap points on the world: must be rebuilt on every resize. Moving cards by script after a drop: fights the player's hand |
| Background | A 360° photo | A built 3D room: much more work, and TTS would have to load it for every player |

## How it works

### Choosing a seat

```
+--------------------------------------+
| Choose your seat                     |
|  * Red     Sam (you)                 |
|  * Blue    Sam               taken   |
|  * White   empty            [ Sit ]  |
|  * Green   empty, has cards [ Sit ]  |
|                                      |
|  [ New seat ]        [ Stay here ]   |
+--------------------------------------+
```

- It opens for everyone when a save is loaded, and for anyone who connects later, even if TTS has already seated them.
- It lists every seat in turn order. A seat with someone in it can't be chosen.
- Any empty seat can be chosen, including one with cards, so a returning player can get their board back. **[call]** It says "has cards" so nobody takes one by mistake. Whoever sits there sees that hand.
- **New seat** works as Join table does today. In a Round game under way the host is asked first, and at eight seats the button is replaced by "Table is full".
- **[call]** **Stay here** closes the popup. For a spectator it reads **Just watch**.
- **[call]** A spectator always has a small **Choose a seat** button, which replaces Join table. Seated players can reopen the popup from Board Settings.
- **[call]** Two people choosing the same seat: the first gets it, and the other is told and can choose again.
- **[call]** Rewinding should not open it. TTS uses the same event for loading and rewinding, so the builder must find a way to tell them apart. If there is none, the popup opens after a rewind too, and nobody is unseated.
- Known limit: TTS treats all spectators as one color, so when one closes the popup it closes for the others. The small button stays.

### Camera

- The view looks from the player's side, centered on their seat, with the mat, buttons and hand in view. It uses the seat's current position, so it is right in both shapes and at 2 to 8 seats.
- Today Space goes to the middle of the table. This was checked in the owner's game at six seats.
- TTS documents no way for a script to notice Space or set each player's Space view. The builder first spends a short test looking for a workaround, in a scratch table.
- If there is none, the table adds a **Center on my seat** hotkey. Each player binds it to Space once, in TTS's Game Keys menu, and the README explains how. The builder must check that the binding takes over from TTS's own use of Space; if it doesn't, players choose another key.
- **[call]** The camera also centers by itself when you sit down and when your seat moves because the table changed. It does not move when someone else joins a Rectangle table, since your seat stays put.

### Snapping

- Snap points cover deck, graveyard, exile and commander, plus partner while one is added.
- They are part of the seat, so they move with it when the table resizes.
- Cards snap into place facing the seat's player. Face-up or face-down stays as it was.
- The rest of the mat has no snapping.

### Command zone

```
  [ -  Tax 2  + ]     primary
  [ -  Tax 0  + ]     partner, only when there is one
   +-------------+
   | partner     |    top edge showing
  ++------------++
  | commander    |
  |              |
  +--------------+
   Commander's name
     + Partner        becomes "- Partner"
```

- The partner's card sits behind the primary's, with about 0.9 inch of its top edge showing, enough to read its name.
- **[call]** Whichever card is placed first, the primary ends up on top. The two must never merge into a deck.
- The tax counters are about two-thirds of today's size, above the cards. Their rules don't change.
- **+ Partner** is a small button under the commander's name. The old button on the bottom row is removed.
- **[call]** Removing a partner hides its spot and tax but leaves its card where it is. Its tax and damage come back if the partner is added again, as today.
- A card dropped where the two spots overlap goes to the nearer one.

### Table settings

- The console's **Settings** button opens the same settings in a popup window, centered on the host's screen.
- It shrinks to fit small screens. Only the host sees it. Close, or pressing Settings again, hides it.

### Board Settings

```
+------------------------------------------+
| Board Settings                [ Close ]  |
| Playmat                                  |
|  [pic] [pic] [pic] [pic]                 |
|  [pic] [pic] [pic] [pic]                 |
|  Link: [ https://...      ]  [preview]   |
| Highlight color                          |
|  (o)(o)(o)(o)(o)(o)(o)(o)  [ Custom... ] |
|  [ Use my seat color ]                   |
|                        [ Change seat ]   |
+------------------------------------------+
```

- A button with a gear picture replaces **Playmat** on the board's bottom row. With Partner gone too, the remaining buttons spread out.
- The playmat choices work as they do now. **[call]** Picking one no longer closes the window, so you can change the color as well.
- **Highlight color** changes the border shown around your board on your turn. There are eight swatches, and **Custom** opens TTS's own color picker.
- **[call]** It starts as your seat color. Your dot, life total and commander damage markers keep the seat color, because others use them to tell players apart.
- **[call]** The color is saved, moves with the seat, and survives New game, as the playmat does.
- **[call]** As with playmats, you can change only your own board, and the host can change anyone's. The popup shows only to the person who opened it.

### Fireplace

- The background is ["Fireplace"](https://polyhaven.com/a/fireplace) by Greg Zaal, from Poly Haven: a warm lounge at night. It is CC0, so it may be used and shared freely. **[call]** The README credits it.
- It is a still picture, stored in this repository beside the playmats and reduced if needed to load quickly.
- **[call]** The table sets it on loading only when the save still has the old sunset background or none of its own, so a host who picks another background keeps it.

## Constraints

- The constraints of the first design still hold: VisualUI only, all state in Global, and Lua that also runs outside TTS for the tests.
- Saves made before this change must load. Missing values, such as the highlight color, get their defaults.
- Pictures load from the public GitHub repository, so the fireplace and gear must be on `main` before they show in the game.
- The owner has a game in progress. Save it as a separate file before anything is reloaded, and never overwrite that file.

## Test these first

Each could change the design. Use a scratch table, not the owner's game.

1. **Space.** Is there any way for a script to give each player their own Space view? If not, does a Game Keys binding to Space replace TTS's own?
2. **Two overlapping commanders.** Do they snap 0.9 inch apart without merging, and can the script put the primary on top without a visible jump?
3. **Load or rewind.** Can the script tell which one happened?
4. **The fireplace.** Is it the right way up, sharp enough, and not too dark around the table?

## Done when

- After loading, each person can stay, move to an empty seat or add a seat, and nobody loses theirs by loading or rewinding.
- Space, or the bound key, shows your own seat in both shapes, at 2, 6 and 8 seats.
- A card or deck dropped near each spot settles on it, in seats on every side of the table, and still does after the table resizes.
- The partner sits behind the primary in either order of placing, and **Untap** leaves both alone.
- Table settings and Board Settings open over everything, work, and close. Neither comes back open after loading.
- A custom highlight color shows on that player's turn and survives saving and loading.
- The owner's current game opens with its cards, life, commanders and playmats unchanged.
- The automated tests pass, with new ones for seat choice, the command zone, highlight color and loading older saves.
- Still to be checked with a friend: choosing a seat, the camera and the popups from a non-host's screen.

## Left to the builder

Exact sizes, spacing, swatch colors, camera angle and distance, the gear drawing, and file layout.
