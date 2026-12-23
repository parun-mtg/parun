{-# LANGUAGE Safe #-}

module Parun.Types.ExtraTurnPlacement where

-- | CR 500.7: "the specified turn" an extra turn is added directly after: the
-- axis Parun.Types.TakeExtraTurn's `after` is parameterized on.
data ExtraTurnPlacement
  = -- | The turn the effect resolves in, "after this one" (Time Warp).
    ThisTurn
  | -- | The next turn its taker actually takes (Emrakul, the Promised End).
    TakersNextTurn
  deriving (Bounded, Enum, Eq, Ord, Show)
