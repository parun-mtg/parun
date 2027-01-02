{-# LANGUAGE Safe #-}

module Parun.Types.ManaSubstitute where

import qualified Parun.Types.Filter as Filter

-- | What a cost lets its payer spend, one at a time, rather than pay one mana
-- of the total cost.
data ManaSubstitute keyword
  = -- | CR 602.1e: tap a matching permanent, for a mana of any kind.
    TapPermanent (Filter.Filter keyword)
  | -- | CR 609.4b: a loyalty counter off a matching permanent, as mana of any color: not {C} or {S}.
    SpendLoyalty (Filter.Filter keyword)
  deriving (Eq, Ord, Show)
