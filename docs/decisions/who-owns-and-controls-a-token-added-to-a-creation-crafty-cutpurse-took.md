# Who owns and controls a token added to a creation Crafty Cutpurse took

- **Question**: Bob would create two Goblins, and Alice's Crafty Cutpurse has
  them created under her control instead. Her Queen Allenal of Ruadach then
  adds a Soldier, or Bob's Academy Manufactor turns his Food into one of each.
  Who owns the Soldier, and who controls the tokens the Manufactor adds? Does
  the Queen's effect apply at all, when Alice creates nothing? And who owns the
  one Soldier when Bob and Carol create at once?
- **Rules**: CR 111.2, 608.2f, 614.5, 614.6, 616.1b (CR of 2026-11-06). Crafty
  Cutpurse's rulings of 2018-01-19 speak only of the tokens the effect names;
  Worldwalker Helm's of 2024-04-12 tells the player creating a token from the
  others in the event. On one wording, "would be created under your control",
  the rulings disagree: Quina, Qu Gourmet's (2025-06-06), Peregrin Took's
  (2023-06-16) and Donatello, the Brains' (2026-01-27) want you to be the one
  creating the tokens, and Chatterfang, Squirrel General's (2025-01-24) says you
  need not be. Queen Allenal's (2022-09-09) and Chatterfang's (2021-06-18) apply
  an effect changing under whose control a token would be created before their
  own.
- **Decision**: Bob owns every token of the event and Alice controls every one.
  A replacement modifies the one creation, which Bob still makes, so what it
  adds is created by him (CR 111.2), under the control the event now has.
  "Under your control" asks only that control, so the Queen, Quina, Peregrin
  Took, Donatello and Chatterfang all apply for Alice; "if you would create"
  (Academy Manufactor, Worldwalker Helm, Xorn) asks who creates. Of several
  players creating at once, the first in APNAP order creates and owns the one
  added token.
- **Rejected**: Alice owning the Soldier, since Queen Allenal's effect creates
  nothing itself: "those tokens plus" a Soldier are what the event creates.
  Bob controlling what his Manufactor adds, since the event it modifies
  already creates under Alice's control, and Crafty Cutpurse has had its one
  opportunity (CR 614.5). The three rulings wanting a creator, since the text
  they gloss names only control, and applying the taking effect first, as Queen
  Allenal's ruling does, would be idle if hers then could not apply. One added
  token for each creator, since theirs is one event (CR 608.2f, 614.5).
- **Site**: `Parun.Engine.Event.Core.apply`'s `TokenR` arm. Proved by the
  scenarios
  `brand-returns-the-tokens-crafty-cutpurse-took-to-the-player-who-created-them`,
  `crafty-cutpurse-leaves-the-opponent-the-creator-for-if-you-would-create` and
  `queen-allenal-adds-one-soldier-to-the-humans-slaughter-specialist-has-each-opponent-create`.
- **Issue**: #14755, #15050.
