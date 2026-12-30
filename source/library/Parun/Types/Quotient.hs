{-# LANGUAGE Safe #-}

module Parun.Types.Quotient where

import qualified Parun.Types.Rounding as Rounding

-- | The payload of Parun.Types.Arithmetic's Quotient arm, rounded the way the
-- card prints (CR 107.1a).
data Quotient quantity = MkQuotient
  { rounding :: Rounding.Rounding,
    -- | The dividend.
    quantity :: quantity,
    -- | What it is divided by; Parun.Engine.Quantity.divide says what 0 or less answers.
    divisor :: quantity
  }
  deriving (Eq, Ord, Show)
