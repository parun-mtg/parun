# Whose range cuts a vote another player chooses

- **Question**: Illusion of Choice has its caster choose how each player votes.
  Under limited range, is a vote for an object or player cut to the voter's
  range, the caster's, or both?
- **Rules**: CR 701.38a, 801.5a, 801.5b, 801.10; CR of 2026-11-06.
- **Decision**: Both, on top of the range of the vote's own controller. CR
  701.38a makes voting the voter's choice, and the caster is the player asked,
  so CR 801.5a binds each. A word is neither an object nor a player (CR
  801.5b), so it is never cut. A voter with nothing left casts no ballot (CR
  101.3).
- **Rejected**: The voter's alone: the caster would choose an object outside
  their own range, which CR 801.5a forbids whoever is asked. The caster's
  alone: a player would vote for an object they could not choose, though the
  effect changes who chooses, not what the voter may vote for.
- **Site**: `Parun.Engine.Resolve.Arms.Zones.vote`'s `cast`; scenario
  `cr-801-5a-illusion-of-choice-s-caster-votes-only-for-permanents-within-both-ranges`.
- **Issue**: #15978.
