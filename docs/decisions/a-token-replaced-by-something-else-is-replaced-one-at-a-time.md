# A token replaced by something else is replaced one at a time

- **Question**: Bob would create three Treasures at once, his first this turn.
  Alice's Dockbreacher says "If an opponent would create a treasure token beyond
  the first one they create each turn, instead you draw a card"; her The No Mana
  Bard, "If a player would create a Treasure token, instead an opponent of your
  choice loses 2 life". Is a creation replaced whole or token by token, and how
  often does Alice draw, or choose an opponent?
- **Rules**: CR 111.1, 614.1a, 614.5, 614.6 (CR of 2026-11-06); neither card
  has a ruling (MTGJSON, 2026-12-30).
- **Decision**: Token by token. Under Dockbreacher Bob creates one Treasure and
  Alice draws two cards; under the Bard three times an opponent loses 2 life,
  Alice choosing anew each time. Whatever else the creation would make is still
  created. "The first one" is the first Treasure Bob creates in the turn, so one
  another effect replaced does not use it up, and one created before
  Dockbreacher entered, or by an earlier part of the same instruction, does.
- **Rejected**: One draw, or one loss of life, for the whole creation: both cards
  speak of "a" token, where the replacements that act once for an event say "one
  or more tokens" (Queen Allenal of Ruadach). Counting creations rather than
  tokens, for the same reason: "the first one" is a token.
- **Site**: `Parun.Engine.Event.Core.apply`'s `TokenR` arm and
  `Parun.Engine.Replacement.sparedTokens`. Proved by the scenarios
  `dockbreacher-draws-for-each-of-an-opponent-s-treasures-past-their-first-each-turn`,
  `dockbreacher-counts-the-treasures-one-seize-the-spotlight-has-made-so-far`,
  `dockbreacher-counts-the-treasures-made-at-once-by-master-of-ceremonies-in-separate-creations`,
  `dockbreacher-leaves-the-other-tokens-of-a-mixed-creation` and
  `the-no-mana-bard-costs-an-opponent-of-your-choice-two-life-for-each-treasure`.
- **Issue**: #16885.
