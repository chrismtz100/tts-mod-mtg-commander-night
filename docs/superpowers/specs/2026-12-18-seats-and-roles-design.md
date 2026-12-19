# Seats and roles

**Wanted:** sitting down takes one click and doesn't feel choppy. People who only want to watch, or to be Game Master, choose that just as easily. Players can swap places until the game starts, and never during it.

**Not wanted:** anyone seeing a hand by changing seats, or a board left without its owner's deck.

## Decided by the owner

| | Sees hands | Can touch |
|---|---|---|
| Player | their own | as now |
| Spectator | none | nothing |
| Game Master | all | everything except the dice cannons |

- Swapping is always possible before the game starts, never during it.
- In a swap the boards trade places. Each player keeps their color, deck, hand, playmat, life and settings.

## Proposed to the owner, with no objection so far

- **Play** seats you at once. Choosing a color is optional.
- The host approves a Game Master. A host who wants to be Game Master needs no approval.
- Swapping with someone needs their yes. Moving to an empty place doesn't.
- Someone who has been Game Master during a game can't play until the next one.
- People can still join mid-game, and someone who dropped out gets their own seat back.

## What people see

Everyone who arrives without a seat:

```
            Welcome to Commander Night
  [   Play   ]   [   Watch   ]   [ Game Master ]
   sit down       no hands,        sees all hands,
   right away     hands off        no cannon
              Choose a color instead
```

After **Watch**, this shrinks to a strip at the bottom: `You're watching  [Play]  [Choose a color]  [Game Master]`. TTS shows all spectators the same window, so one of them closing it does so for the others. The strip has the same choices, so nobody loses anything.

**Choose a color** lists the seats, with **Sit** on each free one. **Change seat** in Board Settings opens the list for seated players: **Swap** beside a person, **Move here** beside an empty place. During a game it says "Seats are locked until the next game" and has no such buttons.

The person asked sees `Ana wants to swap places with you. [Swap] [No thanks]`. The question goes away after 30 seconds, or when either leaves or the game starts. Each person can have one open request at a time.

## Rules

**When seats are locked.** From **Start**, before the cannons roll, or from **Set turn**, until **Reset for a new game**. If the roll is called off, they unlock. Pausing the clocks doesn't unlock them. Start has to wait while boards are moving.

**Play** gives you, in this order: the seat you had; a free seat with no cards that nobody has played from; a new seat. A new seat in a Round game under way still needs the host's yes.

**A seat that holds someone else's cards** needs the host's yes, before or during a game, because its hand would be seen.

**TTS's own color menu.** While seats are locked, a player who changes to another color is put back. Leaving to watch is always allowed, and so is returning to your own seat. Before the game, the menu follows the rule above about someone else's cards. If the host makes someone Game Master there, that counts as approval.

**Game Master.**
- Uses TTS's Black seat, which holds one person and shows them all hands.
- Can use every board, the community board, the console and settings. Questions such as "Start a new game?" go to whoever pressed the button.
- Can't fire, aim, set up or clear a cannon, or drop a die on one. A host who is Game Master can't either. Pressing Start still makes the players' cannons roll.
- Letting people in stays with the host.

**Spectator.** Uses TTS's Grey seat. Our panels refuse them too, including a host who watches. That host keeps the console and lets people in, so the game can't get stuck. Hiding the scoreboard and joining still work, as they only concern the spectator.

## Less choppy

- One camera move on sitting down. Now TTS resets the camera and we move it again half a second later. Measured in TTS: two frames is the soonest our move holds, so we use three.
- "Making a seat for Ana..." shows from the click until they sit.
- In a swap, only the two players who move have their camera moved, once.

## How it is built

- `mtg/roles.lua`, new and without TTS calls: who may do what, and whether seats are locked. Every panel action and die dropped on a cannon asks it. It replaces `State.canEdit`.
- `State.swap(s, a, b)` trades two places in `slots` and `order`. `Mover.resize` already carries boards and hands, hides cards on the way and saves a rewind point. At a round table, swapping also changes the turn order.
- The lock is checked again when a queued swap begins.
- `mtg/panels/seats.lua` draws the welcome, strip, list and questions. Joining moves out of `global.lua` into `mtg/seating.lua`.
- New files are required with slashes: see findings.
- The save gains who had each seat and who has been Game Master, as Steam IDs, so a game continued next week knows its players. New game clears both. The README's warning about committing saves with Steam names will mention IDs too. Older saves load as before.

## Approaches

- **Boards trade places, chosen:** decks and hands stay with their owners. The most work, and two boards visibly move.
- **People trade colors:** instant, but each would see the other's hand and leave their own deck.
- **Trade colors while both boards are empty:** simplest, but stops working once a deck is imported.

For the roles, TTS's own Grey and Black seats are the only sensible base: they already decide who sees hands.

## To check in TTS first

1. `changeColor("Black")` from a script seats a Game Master who isn't the host.
2. A Game Master who isn't the host can move cards on any board and in any hand. If TTS's permissions stop them, the README says which to turn on.
3. How soon after a change of color the camera can be moved.

Then `tests/` covers the role table, the lock, swapping in both shapes, requests that expire, two people asking at once, and being put back. Two real people on two computers remains a check for the owner.
