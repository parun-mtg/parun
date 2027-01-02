# Whether each Jimothy is your commander

- **Question**: The Tale of Jimothy says that if it is your commander, "Jimothy
  is also your commander". Its first chapter may make several, at once (Parallel
  Lives) or over the game. Which are commanders, and from when?
- **Rules**: CR 903.3, 903.3b, 903.9a, 903.9b, 903.10a, 111.6, 614.12; no
  ruling; CR of 2026-11-06.
- **Decision**: Every token the chapter creates while the Saga's card is its
  creator's commander, each a commander of its own from its creation, so its
  entry sees it as one and its combat damage is counted apart from another
  Jimothy's. A token isn't a card, so none is offered the command zone. A copy
  of one, which the chapter did not create, is no commander, as a copy of a
  commander card is none.
- **Rejected**: Only the first Jimothy: the sentence has no such limit, and the
  first usually dies before the Saga is cast again. All of them as one
  commander: CR 903.10a asks for the same commander, and they are different
  objects.
- **Site**: `Parun.Engine.Event.Create.createTokens` and
  `Parun.Engine.Commander.designateToken`, proved by the scenarios
  `commander/the-tale-of-jimothy-as-a-commander-makes-each-of-two-jimothys-one`
  and `commander/the-tale-of-jimothy-as-a-commander-makes-jimothy-one-as-he-enters`.
- **Issue**: #16857.
