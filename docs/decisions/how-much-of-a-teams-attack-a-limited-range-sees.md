# How much of a team's attack a limited range sees

- **Question**: Under shared team turns the active team has one combined
  attack. In an Emperor game, a permanent reading "whenever one or more
  creatures attack" (Lightmine Field) may have one attacking player within
  range and that player's teammate outside it. Does it trigger, and on which
  creatures?
- **Rules**: CR 801.7, 801.11, 805.10a, 805.10b, 603.2c; CR of 2026-11-06. No
  ruling on these cards speaks to teams or ranges.
- **Decision**: It triggers once if a player within range attacks, on the
  creatures of the attacking players within range alone. Those creatures
  attacking are one or more creatures attacking entirely within the range.
- **Rejected**: Not triggering, the whole combined attack being the trigger
  event and part of it out of range (CR 801.7): one creature attacking far away
  would silence the Field for the player beside its controller, and CR 801.11
  keeps that attack from being seen at all. Counting the whole attack: CR 801.11
  again.
- **Site**: `Parun.Engine.Event.Binding.declaringPlayers`, proved by the
  scenario
  `cr-801-7-lightmine-field-sees-the-in-range-part-of-a-combined-attack`.
- **Issue**: #15583.
