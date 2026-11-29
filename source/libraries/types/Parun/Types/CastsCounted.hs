module Parun.Types.CastsCounted where

import qualified Numeric.Natural as Natural

-- | CR 601.2i: which of this turn's casts a CR 601.3 cast limit counts.
data CastsCounted
  = -- | Every cast this turn (Rule of Law's "each turn").
    EachTurn
  | -- | The casts after the effect began (Irencrag Feat's "one more").
    FromNow
  | -- | The casts after the first this many in the turn's log: FromNow as baked.
    AfterFirst Natural.Natural
  deriving (Eq, Ord, Show)
