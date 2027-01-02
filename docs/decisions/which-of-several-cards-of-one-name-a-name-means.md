# Which of several cards of one name a name means

- **Question**: Unstable prints six different cards named Ineffable Blessing,
  told apart by the letter of their collector numbers. Which does an effect
  naming a card get, which does a deck list's bare name bring, and how many
  cards are they to a card picked at random?
- **Rules**: CR 108.1, 201.2a, 201.4 (CR of 2026-11-06): objects with one name
  have the same name, and a player chooses a name, not a card. No rule or
  ruling has two cards in the Oracle reference under one name.
- **Decision**: The name means the variant lettered `a`, in a deck list, a
  scenario and an effect that names a card. A printing named beside it, `(UST)
  113c`, is the variant printed there. A choice of a card name offers the name
  once. To a card picked at random from the reference each is a card of its own,
  as is the second card of any other name (Joven and Chandler). To the copy
  limit (CR 100.2a) all are one name.
- **Rejected**: Having the player choose which: the effect asks for a name, and
  they have given it. Refusing the bare name as ambiguous, by which an effect
  naming it would find no card.
- **Site**: `Parun.Engine.Card.ownsName`, which `Parun.Registry` and
  `Parun.Interpreter.referenceCards` read, and `Parun.DeckList.resolveAt`. Proved
  by `Parun.RegistrySpec`'s "CR 201.2a of the variants an un-set letters, the
  first answers to their name, and each to its key", `Parun.DeckListSpec`'s "a
  printing's letter picks its variant, and a bare name is the first",
  `Parun.LegalitySpec`'s "CR 100.2a / 201.2a the variants an un-set letters are
  one name to the copy limit" and the scenario
  `conjure/a-random-card-of-the-reference-can-be-the-second-card-of-a-name`.
- **Issue**: #16902.
