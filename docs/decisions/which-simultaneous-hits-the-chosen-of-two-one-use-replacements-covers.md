# Which simultaneous hits the chosen of two one-use replacements covers

- **Question**: Alice has activated Glarecaster twice, naming bob and carol,
  and two attackers damage her at once. Each redirect reaches both hits. Does
  she choose once for both, or once per hit, spending both? And if one hit is
  on Glarecaster and one on her?
- **Rules**: CR 510.2, 614.3, 616.1, 616.1f; Glarecaster's ruling (2004-10-04)
  has one redirect only; CR of 2026-11-06.
- **Decision**: Once for each object or player affected. The redirect chosen
  takes every hit on that recipient it reaches, and the other keeps its use.
  A hit on another recipient is chosen for separately, so both may be spent
  there. A redirect the chosen one leaves a hit to (one naming another source)
  is still offered for it. A one-use prevention reaching both hits (Circle of
  Solace) is one of these rows.
- **Rejected**: Once per hit: the redirect applied first moves the whole of
  the damage to alice, leaving the second nothing to modify (CR 616.1f). Once
  for the batch: CR 616.1 gives the choice for "an object or player", and two
  recipients can have two choosers.
- **Site**: `Parun.Engine.Replacement.withoutPassedOver`, proved by the
  scenarios "glarecaster-activated-twice-spends-one-redirect-on-two-simultaneous-hits",
  "glarecaster-activated-twice-may-split-damage-to-itself-from-damage-to-its-controller"
  "glarecaster-taking-one-hit-leaves-another-to-a-redirect-naming-its-source",
  "glarecaster-activated-twice-still-meets-the-hit-a-redirect-naming-another-source-left"
  and "circle-of-solace-chosen-over-glarecaster-prevents-both-hits-and-leaves-the-redirect".
- **Issue**: #14534.
