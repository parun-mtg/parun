# Whether a Siege cast transformed keeps its choices

- **Question**: The Battle of Dragon Brothers has Bolas or Ugin chosen as it
  enters, and its back face, Fate Reforged, labels its chapters "(Bolas)" and
  "(Ugin)". The defeated battle is exiled and the card cast, a new object each
  time. Which word do the chapters read?
- **Rules**: CR 310.12b, 400.7, 607.1, 607.2d; CR of 2026-11-06. CR 607.1 links
  abilities printed on one object, and CR 400.7 has the new object remember
  nothing; the card has no ruling.
- **Decision**: The spell cast as a Siege is defeated takes the choices that
  Siege's own abilities had made, and the permanent it becomes keeps them, as a
  copy of the spell does (CR 707.10). No other object change carries them, so
  Fate Reforged reached another way, or cast before the word was chosen, has
  none, and its first chapter, one ability with a form for each word, does
  nothing.
- **Rejected**: Nothing carried, which leaves the labels without a meaning.
  Carrying the choices for as long as the card is in exile, or back to the
  front face, which chooses anew. Handing them to a card whose Siege was a copy
  of the one that chose, whose other face is not the labelled one.
- **Site**: `Parun.Types.OfferCast`'s `handingChoices`, set by
  `Parun.Engine.Battle.siegeDefeat`, proved by the scenarios
  `the-battle-of-dragon-brothers-*` and
  `a-copy-of-fate-reforged-reads-the-word-chosen-for-the-battle`.
- **Issue**: #16899.
