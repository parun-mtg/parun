{-# LANGUAGE Safe #-}

module Parun.Types.ExilePermanents where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Zone as Zone

-- | The payload of Parun.Types.CostComponent's ExilePermanents arm: CR 118.1's
-- cost written as an exile (CR 406.2), spent by exiling exactly this many
-- objects the payer chooses out of the ones the Filter admits in the zone: the
-- battlefield (Food Chain) or the stack (Nivmagus Elemental, CR 112.1, 112.1a).
data ExilePermanents keyword = MkExilePermanents
  { count :: Natural.Natural,
    whichPermanents :: Filter.Filter keyword,
    zone :: Zone.Zone
  }
  deriving (Eq, Ord, Show)
