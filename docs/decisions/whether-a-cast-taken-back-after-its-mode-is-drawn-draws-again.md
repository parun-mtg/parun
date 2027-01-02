# Whether a cast taken back after its mode is drawn draws again

- **Question**: A player casts Who's That Praetor?, sees which mode is drawn
  at random, and activates no mana abilities to pay for it. Is the cast simply
  reversed, and if it is, does casting the card again draw a new mode?
- **Rules**: CR 118.3c, 400.7, 601.2b, 601.2h, 700.2a, 734.1, 734.2; Seek Bolas's
  Counsel's ruling of 2019-11-12; CR of 2026-11-06.
- **Decision**: The ruling says a player can't choose not to finish casting a
  spell whose random mode has been chosen unless there's no way to finish. So
  the cast is made again at once with the mode drawn, and again after each
  failure, until the same answers fail twice (the draw counts as an answer), as
  a cast an effect forces is. Then it stands reversed, and the mode stays drawn
  for that card while it is the same object (CR 400.7) and the mode can be
  chosen. Targets drawn at random stand the same way, with the number and the
  division drawn beside them (High Troller's ruling of 2019-11-12), and so does
  an activation's draw, until that ability is activated.
- **Rejected**: Reversing the cast and drawing anew the next time, which lets
  a player redraw until they like the mode. Asking without end, which never
  leaves a cast that can't be completed. Paying for the player, who chooses
  what to pay with.
- **Site**: `Parun.Engine.Cast.castSpellWith` and `castProposed`. The scenarios
  whos-that-praetor-declined-at-its-payment-is-asked-again-for-the-mode-drawn,
  whos-that-praetor-overpriced-by-its-replicate-is-asked-again-for-the-mode-drawn
  and whos-that-praetor-taken-back-and-cast-again-keeps-the-mode-drawn prove
  it, and for targets `Parun.Engine.Target.drawTargets` and
  `Parun.Engine.Activate.activateAbilityWith`, which
  high-troller-s-drawn-target-stands-when-the-cast-is-taken-back,
  high-troller-s-drawn-target-stands-when-an-activation-is-taken-back and
  orcish-catapult-s-drawn-number-and-division-stand-when-the-cast-is-taken-back
  prove.
- **Issue**: #14011, #16883.
