# Whether a shuffle in its own sentence follows a declined search

- **Question**: Clarion Ultimatum's "For each of those permanents, you may
  search your library ... . Put those cards onto the battlefield tapped, then
  shuffle." prints the shuffle outside the sentence holding the "may". When its
  caster declines to search, or can't, does the library still shuffle?
- **Rules**: CR 608.2c, 608.2d, 701.23h; Leonin Arbiter's rulings of 2011-01-01;
  Doubling Chant's of 2011-09-22; CR of 2026-11-06.
- **Decision**: Yes. The "may" governs its own sentence, and the next one is an
  instruction of its own (CR 608.2c). Doubling Chant prints the same template,
  and its ruling keeps the two apart: with no creatures "you may still search
  your library and you must shuffle your library".
- **Rejected**: No shuffle, from Leonin Arbiter's ruling that under "You may
  search your library . . . then shuffle your library" a player who can't choose
  to search won't shuffle. Read here as the one-sentence template ("you may
  search ..., put it into your hand, then shuffle"), whose shuffle the "may"
  covers. Reaching across a sentence, it would contradict Doubling Chant's.
- **Site**: `data/cards/clarion-ultimatum.json` and
  `data/cards/doubling-chant.json`, whose last clause has no `optionality`.
  Proved by the scenarios
  `clarion-ultimatum-s-declined-search-is-no-search-to-archivist-of-oghma` and
  `clarion-ultimatum-under-leonin-arbiter-is-not-offered-its-search`.
- **Issue**: #14591.
