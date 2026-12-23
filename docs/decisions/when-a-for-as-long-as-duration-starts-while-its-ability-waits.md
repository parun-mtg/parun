# When a "for as long as" duration starts while its ability waits

- **Question**: CR 611.2b has an effect do nothing if its "for as long as"
  duration ended before the effect would first apply. From when is a waiting
  ability's duration followed? Braided Net ("Tap another target nonland
  permanent. Its activated abilities can't be activated for as long as it
  remains tapped") targets a creature already tapped, which is untapped and
  tapped again in response. And does a copy of an ability inherit a duration
  that has already ended (Lithoform Engine copying Rubinia Soulsinger's)?
- **Rules**: CR 611.2b, 707.10; Seasinger's 2007-09-16 ruling, "checked
  continually, starting when the ability is activated"; Rubinia Soulsinger's
  2009-10-01 ruling, "even if it becomes tapped again right away"; CR of
  2026-11-06.
- **Decision**: From when its spell or ability is on the stack, a copy's own
  from when the copy is, once the condition first holds. A condition measuring
  an object that an earlier instruction of the same ability names is not
  followed: that instruction starts the duration, so Braided Net's applies.
- **Rejected**: Following every condition alike. The rulings are on conditions
  the ability finds already true and leaves alone. Here the ability itself
  makes the condition true, and having been tapped beforehand would leave the
  target worse held than one never tapped. For a copy: inheriting the
  original's ended duration, when the copy never waited through the lapse.
- **Site**: `Parun.Engine.WaitingPeriod.followed` and `sample`, proved by the
  scenarios
  `braided-net-forbids-a-creature-already-tapped-that-untapped-and-tapped-again-in-response`
  and
  `rubinia-soulsinger-s-ability-copied-after-its-duration-ended-takes-the-copy-s-target`.
- **Issue**: #14577.
