# When effects Staying Power kept end

- **Question**: Staying Power says "'Until end of turn' and 'this turn' effects
  don't end." When it leaves the battlefield, when do the effects of earlier
  turns it kept end?
- **Rules**: CR 514.2, 611.2a, 611.3a; Staying Power has no rulings. CR of
  2026-11-06.
- **Decision**: At the next cleanup step it is not there for.
- **Rejected**: As it leaves: CR 514.2 ends such effects in the cleanup step and
  nowhere else. Never, their turn being over: the static ability applies only
  while Staying Power is there (CR 611.3a), so it makes no duration permanent.
- **Site**: `Parun.Engine.PlayerEffect.turnEffectsLast`, proved by the scenario
  `staying-power-keeps-this-turn-effects-until-it-leaves`.
- **Issue**: #16614.
