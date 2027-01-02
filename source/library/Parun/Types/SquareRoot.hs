{-# LANGUAGE Safe #-}

module Parun.Types.SquareRoot where

import qualified Parun.Types.Rounding as Rounding

-- | The payload of Parun.Types.Arithmetic's SquareRoot arm, rounded the way the
-- card prints (CR 107.1a).
data SquareRoot quantity = MkSquareRoot
  { rounding :: Rounding.Rounding,
    -- | What it is the root of; Parun.Engine.Quantity.squareRoot says what a negative one answers.
    quantity :: quantity
  }
  deriving (Eq, Ord, Show)
