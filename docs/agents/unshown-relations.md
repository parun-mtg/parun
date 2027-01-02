# Relations no seat sees

An object's relation to another that a player tracks is a
`Parun.Types.ObjectLink` constructor, and what affects a permanent is a
`Parun.Types.AffectedBy` entry. The relations below are recorded in the game
and deliberately in neither. Add a line for each new one, saying why. A
`GameState.links` map's reason is at its match, in
`Parun.Engine.PlayerView.objectLinks`.

- Which permanent made an ordinary token: not recorded, read by no rule, and
  recording it could make identical tokens distinguishable. A token whose text
  names its creator shows it.
- `Snapshots.boardAsCast`: pairs a permanent with the spell it was (CR 400.7d)
  so its own text can read the board that spell was cast on (CR 601.2i; Orator
  of Ojutai).
- `ExilePlayPermission.resolution`: the resolved spell or ability that granted
  the permission, gone once it resolves; read only to scope CR 400.7h's "that
  effect".
- `Binding.sacrificedAsEntered`: permanents sacrificed as this one entered (CR
  614.1c), all gone (CR 400.7); read only by its own characteristic-defining
  ability (Wood Elemental).
- `Binding.devoured`, `LastKnown.devoured`: permanents it devoured (CR
  702.82b), all gone; read only by its own abilities (Marrow Chomper, Voracious
  Dragon).
- `Object.damageBySource`: the total is shown; the breakdown is read only by CR
  704.5g under `LethalDamage.DealtByOneSource` (Ogre Enforcer).
- `Object.castInstance`: whose effect granted the blitz or evoke a spell was
  cast for (CR 702.152b, 702.74a); the cost prompt names the granter (Henzie
  "Toolbox" Torre, Ashling, the Limitless).
- `ReturnEnding.Planeswalked`: the plane whose leaving ends an exile (Jace's
  Thuuuuunder Junction). It is the card that exiled the object, which the
  object already shows.
- `Bookkeeping.drawnTargets`: the targets randomness gave a cast or activation
  since reversed (CR 734.1), kept only so the next attempt draws nothing anew
  (High Troller).
