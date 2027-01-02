# What a permanent a restart leaves on the battlefield keeps

- **Question**: New Magic Game Plus restarts the game but leaves lands and
  Equipment on the battlefield. CR 728.5 lets an effect exempt "certain cards"
  and says only that they are not in their owners' decks. What of a token, and
  what does a permanent left there keep from the old game?
- **Rules**: CR 110.2, 400.7, 611.2a, 704.5n, 728.1, 728.2, 728.5, 728.5a; Karn
  Liberated's ruling of 2020-08-07, "No actions taken in the game that was
  restarted apply to the new game"; CR of 2026-11-06.
- **Decision**: It stays the same object, a token too: tapped or untapped, with
  its counters, damage, stickers, the choices made for it, the copy it is for
  good, and its attachment to another permanent left there. One attached to
  something gone is dealt with by state-based actions. Every effect with a
  duration, a control-changing one included, ended with the old game, so it is
  controlled by whoever it entered under.
- **Rejected**: A new object, entering as Karn's cards do: the card says "leave
  on the battlefield", and nothing moves it (CR 400.7). Shuffling a token's card
  away or ending the token: "lands and Equipment" names permanents (CR 109.2).
  Keeping the old game's effects, against Karn's ruling.
- **Site**: `Parun.Engine.Setup.exemptFrom` and
  `Parun.Types.Object.endEffects`, proved by
  `data/scenarios/new-magic-game-plus-restarts-the-game-around-its-lands-and-equipment.json`.
- **Issue**: #16919.
