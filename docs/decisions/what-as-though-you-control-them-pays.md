# What "as though you control them" pays

- **Question**: The Fearsome Flock's "You may activate abilities of artifacts
  your opponents control as though you control them" lets its controller
  activate Wayfarer's Bauble. May they pay "Sacrifice this artifact" with an
  artifact they don't control? Does the pretence reach further, to a cost that
  sacrifices some artifact "you control", or to summoning sickness?
- **Rules**: CR 302.6, 602.2, 602.2b, 606.3, 609.4, 701.21a (CR of 2026-11-06);
  the card has no rulings.
- **Decision**: Paying the cost is part of activating (CR 602.2b), so CR 609.4's
  "treat the game exactly as if" covers each part of the cost that names the
  artifact itself: sacrificing it, returning it, adding or removing its loyalty.
  It goes to its owner's graveyard, sacrificed by the Flock's controller. A part
  that names other permanents reads who controls them: Krark-Clan Ironworks
  sacrifices only artifacts its activator does control. CR 302.6 asks how long
  the creature's actual controller has controlled it.
- **Rejected**: CR 701.21a barring the sacrifice: the same rule would bar the
  activation of half the artifacts printed with a cost, which CR 609.4 was
  written to allow. And every artifact an opponent controls counting as the
  activator's wherever the ability says "you control": "for all other purposes,
  treat the game normally".
- **Site**: `Parun.Engine.PlayerEffect.activatesAsController`. Proved by the
  scenario
  `the-fearsome-flock-activates-opponents-artifacts-as-its-controller-s-own`.
- **Issue**: #16835.
