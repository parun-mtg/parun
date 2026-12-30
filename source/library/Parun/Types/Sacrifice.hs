{-# LANGUAGE Safe #-}

module Parun.Types.Sacrifice where

import qualified Data.Set as Set
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectCount as ObjectCount

-- | The payload of Parun.Types.CostComponent's Sacrifice arm: CR 701.21a as a
-- cost, sacrificing exactly this many matching permanents, or every one.
data Sacrifice keyword = MkSacrifice
  { count :: ObjectCount.ObjectCount,
    whichPermanents :: Filter.Filter keyword,
    -- | What no two of the sacrificed may share (CR 201.2b), a condition on the whole set.
    differentIn :: Set.Set DifferentIn.DifferentIn
  }
  deriving (Eq, Ord, Show)
