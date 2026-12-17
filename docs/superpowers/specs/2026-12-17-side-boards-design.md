# Side boards, dice, counters and turns: design

Date: 2026-12-17. Asked for by the owner, who left the open choices to the builder. Those are marked **[call]** so they can be checked while reading.

## What was asked for

| # | Request | Answer in short |
|---|---|---|
| 1 | A bigger table with space at the sides | Every seat gets a 6 inch board on its left (counters) and on its right (dice and tokens) |
| 2 | The Tab line is cut off on some boards | Playmats and board backs become solid objects, which the line is always drawn over |
| 3 | A dice cannon and a dice chest | A cannon on each right side board, and one chest in the middle |
| 4 | No blue hue; warm or neutral colours | Warm room light, brown felt, warm dark panels |
| 5 | A counters section, with custom counters | A Counters window: for the player, for a card, or any name you type |
| 6 | A way to set whose turn it is | **Set turn** on the middle console |
| 7 | An endless bag of the deck's tokens | Import puts down a bag that refills itself |
| 8 | Names on commander damage | Each player's name is above the number |
| 9 | Steam picture beside the name | Read from Steam's public profile page |
| 10 | Poison counters | Always the first counter, red at 10 |
| 11 | Commander zone further to the top left | Moved to the corner of the mat |
| 12 | No commander name under the zone | Removed |
| 13 | Place in line instead of a grey "End turn" | "You're next", "2nd in line", "3rd in line" |

Not goals: tracking rules automatically (nobody is knocked out by the script), or anything that needs an account, key or upload.

## The table

A seat was 30 x 24 inches. It is now 43 x 24: the same board in the middle, with a half inch gap and a 6 inch side board on each side. Positions on the middle board keep their meaning, so the mat and the card spots work as before.

**[call]** Both sides rather than one, so that boards still sit straight across from each other.

The strip between the rows grows from 8.4 to 10 inches, for the chest and the dice. On Round the boards stand further from the middle: 8 players sit about 54 inches out instead of 39.

Saves from before this change are carried over once, when they are loaded: every board is moved to its new place with its cards, and commanders move to the new command zone.

## Layers

What was found: the line and the panels are both drawn as see-through things, and TTS draws the one nearest to the camera last. So your own board was painted over the line. Scripts can't change that order. Solid objects don't have the problem.

Panels can't simply be put lower either: buttons stop working when they are under the surface that cards rest on.

So from the bottom: felt, turn highlight, board back, playmat (all solid), the invisible surface cards rest on, and the panels with the buttons. The differences are a few hundredths of an inch.

The line can still be hidden where it crosses a button, a number or a label on the board nearest to you. It is visible over the rest of the mat and the board.

**Cost:** a picture of another shape is now stretched to fit the mat, where it used to be cropped. The hint in Board Settings says so.

## Light and colour

The room's light came from the background picture and was lavender on anything white. It now comes from three warm, nearly neutral colours set by the script. This replaces only the light the table came with: if the host has chosen a gradient of their own, it stays. Panels change from blue-greys to warm dark browns, the felt from green-grey to brown.

## Left side board: counters

Poison is always there. Each counter is a row with its name, −, the number and +. Others can be removed with ×. Poison turns red at 10. There is room for seven.

**Add counter** opens a window on that player's screen:

- **On your board:** Energy, Experience, Rad, Storm, Treasure, Tickets, Mana, Cards drawn.
- **On a card:** +1/+1, −1/−1, Loyalty, Charge, Shield, Stun, Lore, Time, Oil, Finality, Quest, Level. Each puts a small marker on the board with its own − and +. Drop it on a card and it travels with the card. Typing a number while pointing at it sets it.
- **Your own:** type any name, then choose **On my board** or **On a card**.

**[call]** A new game sets every seat back to a single poison counter at 0. Markers on the table stay, as cards do. The scoreboard shows poison beside life when a player has any.

## Right side board: dice and tokens

**The cannon** stands at the end nearest the middle and points at the landing place. Choose a die (d2, d4, d6, d8, d10, d12, d20; d2 is a coin), choose how many (1 to 6), press **Fire**. The dice fly to the middle and roll. When they stop, the result is shown on the side board and told to everyone in chat.

- Dropping any die or coin of your own on the cannon fires that one.
- **[call]** Firing again first clears your last shot, but only dice nobody has picked up since. One you took is left alone. Changing the table's shape or size clears them too. **Clear dice** does the same without firing.

**The chest** is in the middle of the table. It holds one of each die and never runs out: drag one out or right-click and Search. The buttons in front of it do the same with one click.

**The token place** is at the near end. Import puts the token bag there, or beside it or on the mat if it is taken.

## The token bag

One bag for each import, holding one of each token. When a token leaves the bag, the script puts a copy back. Dragging repeatedly goes through the tokens in turn; right-click and Search to pick one. Putting a token back doesn't make it appear twice.

## Turns

**Set turn** on the console opens a list of the seats; pressing one gives it the turn. Host only, like the other console buttons **[call]**.

On a board whose turn it isn't, the End turn button shows the place in line, counting only seats with someone in them. Before the first turn it says "Not started".

## Steam picture

TTS gives scripts a player's Steam ID but no picture. Steam's own public page for that ID (`steamcommunity.com/profiles/<id>?xml=1`) holds the address of the picture, also for private profiles, and needs no key. TTS asks the host to allow `steamcommunity.com`, as it does for importing.

The ID goes only to Steam. Each player is looked up once each time the table is loaded. If it is refused or fails, a disc in the seat's colour shows the first letter of the name. The script doesn't store pictures, but a save made while someone is seated can hold the address of theirs on the panel. It is cleared when the save is loaded.

## Approaches considered

- **The line:** lowering panels (buttons die), making panels huge so their centre is further away (only works from one side), or solid mats. Solid mats.
- **Tokens:** TTS's own infinite bag holds one kind only, so a deck would need up to a dozen bags. One bag that refills is tidier.
- **Markers:** TTS's built-in counter is large and has no name. Small markers with a name fit on a card.
- **Dice results:** a random number would be simpler, but real dice are the point of a cannon.

## Done when

- Every request in the table above is seen working in TTS on Rectangle and Round.
- Cards on a board are not disturbed by a shot in most throws (measured: usually within 4 inches on Rectangle, and at most 12 on the largest Round table, still clear of the boards).
- A save from before the change loads with every card on its own board.
- The three decks the owner gave import with their token bags.
