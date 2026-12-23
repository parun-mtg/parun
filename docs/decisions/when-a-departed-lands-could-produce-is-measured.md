# When what a departed land could produce is measured

- **Question**: Squandered Resources sacrifices a lone Cloudpost ("Add {C} for
  each Locus on the battlefield"). Is what it could produce asked on the board
  it left, where it counted itself, or on the one without it?
- **Rules**: CR 106.7, 608.2h; CR of 2026-11-06. Squandered Resources' one
  ruling (2004-10-04) speaks only of a land that can't produce mana, and Mana
  Web's do not mention a land that has left.
- **Decision**: On the board it left: {C}. What a land could produce is
  information about that land, so CR 608.2h reads it as the land last existed,
  its counts, its "if"s and the replacements applying to it included. Mana Web
  asks the same of a land bounced with its trigger on the stack.
- **Rejected**: On the board as the ability resolves: nothing, since no Locus
  is left. CR 106.7's "at that time" could be read so, but it asks what the
  land's own ability would do if it resolved, and the land with that ability
  is on no such board.
- **Site**: `Parun.Types.LastKnown.couldProduce`, filed by
  `Parun.Engine.Event.Leave.lastKnownFrom` and proved by the scenario
  `cr-106-7-squandered-resources-adds-colorless-for-a-lone-cloudpost`.
- **Issue**: #15022.
