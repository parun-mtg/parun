# Whether paying 0 life is life paid to activate an ability

- **Question**: Alice controls Verrak, Warped Sengir and activates Krumar
  Initiate's "{X}{B}, {T}, Pay X life" with X 0. Was life paid to activate it,
  so that she may pay 0 life again and copy the ability for nothing?
- **Rules**: CR 118.3b, 118.11, 119.4, 119.4b; CR of 2026-11-06. No ruling.
- **Decision**: No. CR 119.4 calls paying life losing that much life, and
  0 life lost is no life loss, as CR 119.9 has it for a gain. A payment a
  replacement took whole paid none either
  (`docs/decisions/how-much-life-a-replaced-payment-pays.md`).
- **Rejected**: Yes, since CR 119.4b says a player can always "pay 0 life". It
  makes the 0 payable, and doesn't say that life was then paid. Yes, since CR
  118.11 has a cost paid whatever its actions became. That settles that the
  cost was paid, so the ability is activated; Verrak asks whether life was.
- **Site**: `Parun.Engine.Binding.setLifePaid`, proved by the scenario
  `verrak-does-not-trigger-on-krumar-initiate-activated-for-0-life`.
- **Issue**: #15893.
