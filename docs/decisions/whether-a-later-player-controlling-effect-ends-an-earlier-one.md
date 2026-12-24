# Whether a later player-controlling effect ends an earlier one

- **Question**: Alice casts Worst Fears on Carol, then Bob does the same, and
  Bob leaves the game before Carol's next turn. Does Alice control that turn,
  or did Bob's effect destroy hers?
- **Rules**: CR 611.2a, 724.1, 724.1a, 800.4a; CR of 2026-11-06. Worst Fears's
  2014-04-26 ruling only repeats CR 724.1a.
- **Decision**: Alice controls it. "Overwrite" says which effect works while
  several apply, as a later power-setting effect overwrites an earlier one
  without ending it. Bob's leaving ends his effect alone, and hers, whose
  duration has not run out, is then the last one created. The same holds for
  a control already running: a later control that lapses first gives the
  player back.
- **Rejected**: The later effect ending the earlier one for good, so that
  Carol decides for herself. CR 724.1a says which one "works", not that the
  others end.
- **Site**: `Parun.Engine.Resolve.Arms.Damage.controlPlayerNext` and
  `Parun.Engine.Resolve.Common.pushControl`;
  `departure/cr-724-1a-an-earlier-worst-fears-works-once-the-later-one-s-caster-has-left`
  proves it.
- **Issue**: #15584.
