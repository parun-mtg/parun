# How much life a replaced payment pays

- **Question**: Alice controls Font of Agonies and pays 2 life on Bob's turn
  while he controls Bloodletter of Aclazotz, so she loses 4. Does Font count
  the 2 the cost charged or the 4 she lost?
- **Rules**: CR 119.4, 614.1, 614.6; CR of 2026-11-06. No ruling.
- **Decision**: The 4. CR 119.4 calls paying life losing that much life, and
  the payment's loss event is the one the replacement modified. Ashiok, Wicked
  Manipulator's ruling ("You can't choose to pay life instead of exiling
  cards") reads a payment replaced away as no life paid, which the same rule
  gives.
- **Rejected**: The 2 the cost charged, which would separate a payment's
  amount from the loss CR 119.4 says it is.
- **Site**: `Parun.Engine.Event.Core.payLife`, proved by the scenario
  `font-of-agonies-counts-the-doubled-loss-bloodletter-of-aclazotz-makes-of-a-payment`.
- **Issue**: #10424.
