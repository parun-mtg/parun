# Which letters of a rules text are capital letters

- **Question**: capital offense counts "the number of times a capital letter
  appears in its rules text". Do the symbols in the text count, and does a
  creature that lost its abilities, gained some or had a word changed have
  other text?
- **Rules**: CR 107.4, 107.8, 107.15, 111.3, 207.1, 207.2a, 612.1, 613.1f, 707.2,
  708.2a; CR of 2026-11-06. Its rulings count every capital letter, an ability word's too, and its
  reminder text leaves reminder and flavor text out.
- **Decision**: Every capital letter of the Oracle text, an X and the card's own
  name among them. A symbol is not a letter: a mana symbol, {T}, a Saga's chapter
  numerals and a leveler's "LEVEL". The text is what the creature's text box holds
  now: a copied text, an exchanged or a stolen one, one with a word changed, and
  each text of a merged permanent. Losing its abilities takes no text away, and
  gaining one adds none. A face-down creature has no text, and a token the text
  its creation defines.
- **Rejected**: Counting symbols by how Oracle spells them: {R} on the card is a
  picture, and the count would turn on a transcription. No text for a creature
  without abilities: an effect removing abilities changes no text (CR 612.1),
  and the card asks for letters.
- **Site**: `Parun.Engine.RulesText.capitalLetters`. Proved by
  `Parun.RulesTextSpec` and the scenarios named `capital-offense-*`.
- **Issue**: #16916.
