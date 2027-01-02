# Which cards a ban removes

- **Question**: Alice bans Thragtusk with Look at Me, I'm the DCI. Does a Clone
  that copied Thragtusk go? If she bans Clone, does it?
- **Rules**: CR 201.4b-f, 707.2, 708.2a; CR of 2026-11-06. The card bans "a
  card", and removes "all cards with that name in any zone or sideboard". Its
  rulings (2020-02-29) spare tokens and say nothing of a card whose name has
  changed.
- **Decision**: A card is known by its printed names, any face's. The Clone stays
  under a ban on Thragtusk and goes under one on Clone; a face-down Thragtusk
  goes. A melded or merged permanent goes whole if any card of it is banned.
- **Rejected**: The object's current names (CR 707.2). The ban holds for the
  decks of the match's later games, where a card has no other name, and would
  otherwise remove a Clone from one game and not the next, and leave a banned
  card in play for lying face down.
  Taking the banned card alone out of a merged permanent: no rule says what the
  rest is then (CR 731.3 parts one only as it leaves the battlefield).
- **Site**: `Parun.Engine.Removal.removeNamed`, proved by the scenarios
  `look-at-me-i-m-the-dci-stays-a-clone-of-the-banned-card` and
  `look-at-me-i-m-the-dci-takes-a-clone-by-its-own-name`.
- **Issue**: #16884.
