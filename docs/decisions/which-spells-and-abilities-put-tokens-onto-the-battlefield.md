# Which spells and abilities put tokens onto the battlefield

- **Question**: Mishra's Toy Workshop's mana may be spent "only on spells and
  abilities that put tokens onto the battlefield". Which are those, asked before
  any token is made?
- **Rules**: CR 106.6, 111.1, 601.2b, 608.3f. The card has no rulings.
- **Decision**: Those that could create a token as announced. A spell or ability
  counts for any instruction of its chosen modes, whatever "if" or "may" it
  hangs on, and for one in an ability it creates or grants. An "if" about the
  cast itself, such as a kicker or offspring cost paid, is answered by the
  announcement. A spell counts too for an ability of its own that applies as it
  is cast or enters, a Saga's first chapter among them; one watching for any
  permanent to enter doesn't count. An activated ability counts by its own
  effects. Nothing else may be paid for: attack costs, special actions, costs
  paid as something resolves.
- **Rejected**: A permanent spell for its activated or later triggered
  abilities, since casting it puts no token anywhere. Every mode of a modal
  spell, chosen or not. Copies of permanent spells, which become tokens but
  aren't created (CR 608.3f).
- **Site**: `Parun.Engine.TokenMaking`, proved by the `mishras-toy-workshop-*`
  scenarios and `Parun.TokenMakingSpec`.
- **Issue**: #16864.
