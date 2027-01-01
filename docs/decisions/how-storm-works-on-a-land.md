# How storm works on a land

- **Question**: Blustering Barnyard has "Storm (Pretend it works on a land.)".
  When does it trigger, what does it count, and what are the copies?
- **Rules**: CR 702.40a, 305.1, 707.2; no ruling; CR of 2026-11-06.
- **Decision**: When you play the land, you create a token copy of it for each
  spell cast before it was played this turn. The land is no spell and isn't
  counted, and neither is a spell cast in response. The tokens aren't played, so
  they don't trigger.
- **Rejected**: Counting every spell cast by the time the trigger resolves: CR
  702.40a counts those "cast before it". Triggering as the land enters: storm
  asks for the cast, whose match for a land is the play, and the tokens would
  then storm in turn.
- **Site**: `Parun.Engine.Game.castsBeforeLandPlay`, proved by the scenario
  blustering-barnyard-storms-for-the-spells-cast-before-it-was-played.
- **Issue**: #16817.
