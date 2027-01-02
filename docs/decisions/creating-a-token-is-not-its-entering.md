# Creating a token is not its entering

- **Question**: A created token enters the battlefield. Does its entering
  "cause" a "whenever you create a token" ability (Mirkwood Bats, Akim, the
  Soaring Wind), so that Panharmonicon makes it trigger an additional time,
  Torpor Orb silences it and Strict Proctor taxes it?
- **Rules**: CR 111.13, 603.2d, 603.6a, 613.11, 701.7a, 701.7b; CR of
  2026-11-06. No ruling on any of these cards answers it.
- **Decision**: No. The trigger event is the creation, a keyword action
  (CR 701.7a). CR 603.6a's entering abilities are the ones written "enters",
  CR 701.7b tells a token being created from a token entering, and under CR
  111.13 a token can enter without being created.
- **Rejected**: Treating the creation as the entry it makes, since CR 701.7a
  defines it as putting the token onto the battlefield. Hushbringer's ruling of
  2019-10-04 refuses that step for the mirror case: a sacrifice puts a creature
  into a graveyard, yet "whenever you sacrifice a creature" still triggers
  where a creature dying triggers nothing.
- **Site**: `Parun.Engine.Event.Match.watchesCreation`, asked by `enters`,
  `putIntoZone`, `Parun.Engine.Event.Trigger.eventTriggersGiven` and
  `Parun.Engine.Engine.triggeredEvent`. Proved by the scenarios
  panharmonicon-doubles-a-token-s-entering-and-not-its-creation,
  torpor-orb-silences-a-token-s-entering-and-not-its-creation,
  strict-proctor-ignores-an-ability-a-token-s-creation-triggered,
  panharmonicon-doesn-t-double-akim-s-first-creation-each-turn and
  torpor-orb-doesn-t-silence-akim-s-first-creation-each-turn.
- **Issue**: none.
