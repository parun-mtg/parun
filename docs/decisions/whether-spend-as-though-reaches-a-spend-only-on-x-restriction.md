# Whether spend-as-though reaches a spend-only-on-X restriction

- **Question**: Under a spend-as-though effect (Celestial Dawn, Chromatic
  Orrery, Kotose, the Silent Spider), does "Spend only black mana on X" (or
  Emblazoned Golem's "only colored mana ..., no more than one of each color")
  read the mana as it may be spent or as it is?
- **Rules**: CR 601.2h, 609.4b; Celestial Dawn's 2004-10-04 rulings; CR of
  2026-11-06.
- **Decision**: As it is. The restriction is about the mana spent on X, and
  CR 609.4b says such an effect "doesn't change what mana was actually spent".
  Under Celestial Dawn a Plains' white and Llanowar Elves' green pay Emblazoned
  Golem's X of 2, and two white mana do not; under Chromatic Orrery green mana
  pays Consume Spirit's {B} but not its X.
- **Rejected**: The restriction as a payment rule the clause reaches, as if X
  were printed as colored symbols: CR 609.4b's "affects only how the player may
  pay a cost" read that way, with Celestial Dawn's ruling that white may pay "an
  ability that can only be activated by spending another color of mana". That
  ruling's companion says a spell checking "the actual color of the mana ...
  can tell the difference", and X is generic mana in the cost; the restriction
  checks the mana, so it is that companion's case.
- **Site**: `Parun.Engine.Mana.serves` (`demandActual`), fed by
  `Parun.Engine.Cost.splitX`'s `ManaSymbol.ConfinedX`; proved by the scenarios
  emblazoned-golem-under-celestial-dawn-spends-white-and-green-on-x,
  emblazoned-golem-under-celestial-dawn-refuses-two-white-mana-on-x and
  cr-609-4b-chromatic-orrery-does-not-let-green-pay-consume-spirit-s-black-only-x.
- **Issue**: none.
