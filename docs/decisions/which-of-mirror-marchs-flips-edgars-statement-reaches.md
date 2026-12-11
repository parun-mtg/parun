# Which of Mirror March's flips Edgar's statement reaches

- **Question**: Edgar, King of Figaro states that "the first time you flip one
  or more coins each turn" those coins come up heads and you win them. Mirror
  March flips "until you lose a flip". Is the whole run the first time, or only
  its first flip?
- **Rules**: CR 705.2, 705.3, 104.4b (CR of 2026-11-06); Edgar's ruling
  applies the statement to a set of coins flipped "at once", and neither card
  has a ruling on flipping until a loss.
- **Decision**: Only the first flip. Each flip of the run waits on the one
  before it, so none is flipped at once with another; the statement is read
  per flip and is spent once the first is recorded.
- **Rejected**: The whole run is one set of flips, as a multi-coin
  instruction is. Every flip would then be won, and the run could never end
  (CR 104.4b's loop), where the card plainly expects a loss.
- **Site**: `Parun.Engine.Resolve.Arms.Damage.flipCoinArm`'s `untilLost`; the
  scenario `coin/cr-705-3-edgar-wins-only-the-first-of-mirror-march-s-flips`.
- **Issue**: #10422.
