{-# LANGUAGE Safe #-}

module Parun.Types.Quotient where

import qualified Parun.Types.Rounding as Rounding

-- | The payload of Parun.Types.Arithmetic's Quotient arm: CR 107.1a's
-- quotient, rounded the way the CARD prints, so the rounding rides the
-- payload (Aspect of Wolf prints both directions in one sentence).
-- PARAMETRIC in the quantity because Quantity names this record.
data Quotient quantity = MkQuotient
  { rounding :: Rounding.Rounding,
    -- | The dividend.
    quantity :: quantity,
    -- | What it is divided by; Parun.Engine.Quantity.divide says what a
    -- divisor of 0 or less answers.
    divisor :: quantity
  }
  deriving (Eq, Ord, Show)
