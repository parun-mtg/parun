# Who untaps a permanent

- **Question**: Ham Sandwich triggers "whenever you untap another non-Food
  permanent outside of your untap step". Which player untaps one that a spell,
  a cost or a rule untaps?
- **Rules**: CR 502.3, 601.2h, 608.2c, 701.26b; CR of 2026-11-06.
- **Decision**: The player an instruction tells to untap it (Hokori, Dust
  Drinker's "that player untaps a land"), or the controller of the spell or
  ability where it names nobody; the payer of an untap cost; and the active
  player for all that untaps in an untap step, what Seedborn Muse adds to it
  included.
- **Rejected**: The permanent's controller, which would have an opponent's
  spell make you untap. Seedborn Muse's controller, in another player's untap
  step: CR 502.3 has the active player untap, and the Muse only widens what.
- **Site**: `Parun.Engine.Event.Propose.untap`'s callers and
  `Parun.Engine.Engine.untapAll`; the scenarios
  `ham-sandwich-untaps-as-you-untap-another-permanent-by-a-spell-or-a-cost`,
  `ham-sandwich-untaps-when-hokori-has-you-untap-a-land` and
  `ham-sandwich-ignores-your-own-untap-step-and-what-the-active-player-untaps`.
- **Issue**: #16897.
