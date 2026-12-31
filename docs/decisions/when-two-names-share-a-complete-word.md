# When two names share a complete word

- **Question**: Urza's Hot Tub finds a card "that shares a complete word in its
  name with the discarded card". Do "Jace," and "Jace" share one? "Jace's" and
  "Jace"?
- **Rules**: CR 201.1; CR of 2026-11-06. Everythingamajig, with the same words, is
  ruled on for hyphens alone: a hyphenated word is one word.
- **Decision**: Words are what spaces part, compared without case and without the
  punctuation around them. "Jace," is "Jace"; "Jace's" is a word of its own, as
  "Giantbaiting" is.
- **Rejected**: (a) Keeping the comma, which would part "Jace, the Mind Sculptor"
  from "Jace Beleren". (b) Taking a possessive for its noun, which is a part of
  the word and not the complete one.
- **Site**: `Parun.Engine.NameWords.completeWords`, proved by the scenario
  `urzas-hot-tub-ignores-the-punctuation-around-a-word`.
- **Issue**: #16679.
