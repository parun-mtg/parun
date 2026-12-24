# Whether Tempt with Discovery's repeated lands enter together

- **Question**: Tempt with Discovery's "For each opponent who searches a
  library this way, search your library for a land card and put it onto the
  battlefield": do those lands enter at the same time, or one after another?
  With an Island found first, Glacial Fortress enters tapped or untapped.
- **Rules**: CR 608.2c, 608.2f, 701.23h; Tempt with Discovery's rulings of
  2013-10-17; CR of 2026-11-06.
- **Decision**: Together. CR 701.23h makes several searches before one shuffle
  a single instruction to search for all those cards, in a library searched
  only once, so the cards it finds are put onto the battlefield as one action.
  The first land is an earlier instruction and has already entered (CR 608.2c):
  how many more are searched for isn't known until the opponents have.
- **Rejected**: One after another, from the ruling that "the effect happens
  again for you a number of times equal to the number of opponents who
  accepted". It counts the repetitions and says nothing of their timing, and
  Tempt with Vengeance, which searches for nothing, has the same ruling.
- **Site**: `data/cards/tempt-with-discovery.json`, whose loop is not
  `individually` processed (`Parun.Types.ForEach`). Proved by the scenario
  `tempt-with-discovery-s-repeated-lands-enter-together`.
- **Issue**: #15392.
