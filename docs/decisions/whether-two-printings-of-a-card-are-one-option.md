# Whether two printings of a card are one option

- **Question**: Two Elvish Spirit Guides from different sets have the same
  characteristics. Is a player offered one of them, or both?
- **Rules**: CR 109.3, 707.2 (CR of 2026-11-06): a printing is no
  characteristic and not copiable. No rule says what options a player is shown.
- **Decision**: Both. An opponent can tell the two apart, so which one leaves
  is the player's choice. Copies of one printing are still one offer. An
  opponent who saw one of them is left to remember which printing it was:
  their view of a card seen earlier doesn't say.
- **Rejected**: One offer for both, since no rule tells them apart; the engine
  would be choosing which piece of cardboard an opponent sees go.
- **Site**: `Parun.Types.Printing.identity`, which
  `Parun.Engine.Interchangeable.alike` compares as part of the whole object.
  Proved by `Parun.PrintingSpec`'s "two printings of a card in a hand are two
  offers, and two copies of one are one".
- **Issue**: #15258, #15284.
