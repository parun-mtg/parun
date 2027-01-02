{-# LANGUAGE Safe #-}

module Parun.Types.ChoosePawprints where

import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Quantity as Quantity

-- | CR 700.2i: "Choose up to `most` {P} worth of modes", each mode worth its
-- entry in `pawprints`, printed order (CR 107.18). "Worth of modes equal to" is
-- the same (docs/decisions/whether-modes-worth-a-number-of-pawprints-must-total-it.md).
--
-- Parun.Codec.Modal rejects a list whose length is not the mode count, and
-- Parun.Codec.ChoosePawprints a weight of zero, which would let one mode repeat
-- without end.
data ChoosePawprints = MkChoosePawprints
  { most :: Quantity.Quantity,
    pawprints :: Seq.Seq Natural.Natural,
    -- | CR 700.2d: whether one mode may be chosen more than once.
    repeats :: Bool,
    -- | CR 700.2: whether the modes must be worth the whole of `most` ("that total exactly").
    exact :: Bool,
    -- | How many modes may be chosen past the budget, whatever their worth (CastOffer.additionalModes).
    uncounted :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
