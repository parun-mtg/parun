# Whether "that player's next untap step" holds a permanent another player untaps then

- **Question**: Sleep's "Those creatures don't untap during that player's next
  untap step" names a creature that Seedborn Muse's controller has since taken.
  Does the Muse untap it in the named player's untap step?
- **Rules**: CR 502.3, 101.2; CR of 2026-11-06. Seedborn Muse's ruling
  (2004-10-04): an effect not worded "its controller's untap step" can still
  keep a permanent from untapping. Blinding Beam's (2013-06-07) holds every
  player's creatures in the step it names, but names no particular creatures.
  Arbalest Elite's (2011-09-22): "If another player controls Arbalest Elite
  during your next untap step, the part of the effect that keeps it from
  untapping does nothing." Sleep has no ruling on this.
- **Decision**: No: a step named by its player is that step, whoever controls
  the permanent. "Your next untap step" on a permanent of yours (Arbalest
  Elite, Reveka, exert) follows Arbalest Elite's ruling, so the Muse untaps
  one that another player has taken.
- **Rejected**: reading Arbalest Elite's ruling onto Sleep, since it answers
  the words "your next untap step" and Seedborn Muse's ruling points the other
  way.
- **Site**: `UntapScope.WholeUntapStep`, read by
  `Parun.Engine.UntapRestriction.heldWholeStep`; proved by the scenarios
  `cr-502-3-sleep-holds-a-creature-stolen-by-seedborn-muse-s-controller-in-the-target-s-untap-step`
  and
  `cr-502-3-reveka-stolen-by-seedborn-muse-s-controller-untaps-in-your-next-untap-step`.
- **Issue**: #14935.
