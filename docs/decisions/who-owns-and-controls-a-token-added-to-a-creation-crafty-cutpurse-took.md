# Who owns and controls a token added to a creation Crafty Cutpurse took

- **Question**: Bob would create two Goblins, and Alice's Crafty Cutpurse has
  them created under her control instead. Her Queen Allenal of Ruadach then
  adds a Soldier, or Bob's Academy Manufactor turns his Food into one of each.
  Who owns the Soldier, and who controls the tokens the Manufactor adds?
- **Rules**: CR 111.2, 614.5, 614.6, 616.1b (CR of 2026-11-06). Crafty
  Cutpurse's rulings of 2018-01-19 speak only of the tokens the effect names;
  Worldwalker Helm's of 2024-04-12 tells the player creating a token from the
  others in the event.
- **Decision**: Bob owns every token of the event and Alice controls every one.
  A replacement modifies the one creation, which Bob still makes, so what it
  adds is created by him (CR 111.2), under the control the event now has.
- **Rejected**: Alice owning the Soldier, since Queen Allenal's effect creates
  nothing itself: "those tokens plus" a Soldier are what the event creates.
  Bob controlling what his Manufactor adds, since the event it modifies
  already creates under Alice's control, and Crafty Cutpurse has had its one
  opportunity (CR 614.5).
- **Site**: `Parun.Engine.Event.Core.apply`'s `TokenR` arm. Proved by the
  scenarios
  `brand-returns-the-tokens-crafty-cutpurse-took-to-the-player-who-created-them`
  and
  `crafty-cutpurse-leaves-the-opponent-the-creator-for-if-you-would-create`.
- **Issue**: #14755.
