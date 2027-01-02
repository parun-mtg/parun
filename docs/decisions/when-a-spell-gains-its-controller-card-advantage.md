# When a spell gains its controller card advantage

- **Question**: Toofer, Keeper of the Full Grip triggers "whenever a spell you
  control causes you to gain card advantage". Which cards count, over what
  time, and against whom with more than one opponent?
- **Rules**: No CR rule defines card advantage; CR 102.3, 111.6, 601.2, 608.2b,
  608.2n, 731.2; CR of 2026-11-06. Toofer's rulings of 2024-11-08 count the
  card cast, work Divination, Annihilate and Prosperity for 4 in a two-player
  game, and leave out what abilities cause.
- **Decision**: A player's cards are those in their hand and those representing
  the permanents they control. Two changes are added: from just before the
  spell was announced to once it is cast, its costs and the mana abilities
  activated for it included, and from just before it resolves to once it has
  left the stack, before state-based actions. It is card advantage if its
  controller's change is greater than the sum of the changes of the opponents
  still in the game. A spell that doesn't resolve gains none, and a copy, not
  being cast, has the second change alone.
- **Rejected**: Greater than each opponent's change, or than any one's: the
  Prosperity ruling finds a net loss "even with just one opponent", so more
  opponents drawing make it worse, which only a sum does. One measurement from
  the announcement to the end of the resolution: what others do in between is
  not the spell's doing. Counting a spell's own card whatever zone it was cast
  from: the ruling counts Divination as lost from hand.
- **Site**: `Parun.Engine.CardAdvantage`, proved by
  `data/scenarios/toofers-controller-compares-with-the-sum-of-three-players-cards.json`
  and the other scenarios named for Toofer's controller.
- **Issue**: #16901.
