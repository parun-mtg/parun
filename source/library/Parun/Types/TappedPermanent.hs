{-# LANGUAGE Safe #-}

module Parun.Types.TappedPermanent where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 106.12a: which permanent a tapped-for-mana trigger watches.
data TappedPermanent
  = -- | CR 303.4b / 301.6: the permanent the bearer was attached to just after the
    -- event (CR 603.10), Wild Growth's "enchanted land".
    Attached
  | -- | A permanent the Filter admits (Autumn Willow, Harmony's "a land
    -- creature").
    Matching (Filter.Filter Keyword.Keyword)
  deriving (Eq, Ord, Show)
