# What ends a duration until combat on your next turn when it has no combat phase

- **Question**: Brazen Cannonade's "until end of combat on your next turn", when
  False Peace leaves that turn no combat phase. The stated endpoint never comes.
  (With a combat phase, CR 500.5 and 500.5a end it at the first to end, and "your
  next turn" excludes an opponent's.)
- **Rules**: CR 500.5, 500.5a, 500.8, 511.2, 611.2a, 800.4m; CR of 2026-11-06.
- **Decision**: That turn's end: its cleanup step, or after its last step
  where Topsy Turvy puts that step early (the next entry).
- **Rejected**: The point combat would have ended, before the postcombat main.
  Carrying it to a later turn of theirs. CR 800.4m's "neither expire immediately
  nor last indefinitely" is for a departed player only, and Brazen Cannonade's
  rulings of 2022-12-02 are silent.
- **Site**: `Parun.Engine.Expiry.endsAt`'s `AtEndOfCombatOn` arm, proved by
  `Parun.ExpirySpec`'s "CR 500.5a / 500.8 only a combat PHASE of a later turn
  of that player ends it" and "CR 611.2a a next turn with no combat phase
  takes it at its cleanup".
- **Issue**: #525.
