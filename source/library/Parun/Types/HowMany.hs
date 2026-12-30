{-# LANGUAGE Safe #-}

module Parun.Types.HowMany where

import qualified Parun.Types.Quantity as Quantity

-- | CR 608.2d: how many of its candidates a resolution-time choice names.
data HowMany
  = -- | CR 608.2d: exactly that many distinct picks, fewer only where fewer match (CR 609.3).
    Exactly Quantity.Quantity
  | -- | CR 608.2d: any number up to the ceiling, none included; Nothing is no ceiling.
    UpTo (Maybe Quantity.Quantity)
  deriving (Eq, Ord, Show)

-- | The printed singular, every choice's default on the wire.
one :: HowMany
one = Exactly (Quantity.Literal 1)

-- | The Quantity this count reads, where it reads one.
quantity :: HowMany -> Maybe Quantity.Quantity
quantity c = case c of
  Exactly q -> Just q
  UpTo q -> q
