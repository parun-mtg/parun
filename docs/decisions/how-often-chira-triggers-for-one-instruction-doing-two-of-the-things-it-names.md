# How often Chira triggers for one instruction doing two of the things it names

- **Question**: Chira, All In triggers "whenever you discard one or more cards
  at random, select one or more targets at random, choose one or more modes at
  random, flip one or more coins, or roll one or more dice". Flock of Rabid
  Sheep flips two coins and Pokey, the Scallywagg rolls a d20 for one of them:
  one trigger or two?
- **Rules**: CR 603.1b, 603.2, 603.2c, 608.2f, 706.1; CR of 2026-11-06. Chira
  has no rulings.
- **Decision**: Two. "One or more" is part of each act Chira names, so it
  gathers the coins into one occurrence and the dice into another, and rule
  603.2c triggers once for each. An act repeated by separate instructions, or
  by flips each waiting on the last (Crazed Firecat), is an occurrence each
  time.
- **Rejected**: Once for the instruction, which needs a "one or more" over the
  whole list that the card does not print.
- **Site**: `Parun.Engine.Event.Trigger.batchScoped`'s `PlayerActs` arm, proved
  by the scenario
  `chira-all-in/cr-603-2c-one-instruction-that-flips-a-coin-and-rolls-a-die-triggers-twice`.
- **Issue**: #15939.
