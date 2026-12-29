{-# LANGUAGE Safe #-}

module Parun.Types.Sacrifice where

import qualified Data.Set as Set
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectCount as ObjectCount

-- | The payload of Parun.Types.CostComponent's Sacrifice arm: CR 701.21a as a
-- cost, sacrificing exactly this many matching permanents, or every one.
--
-- Parametric in the keyword for the Filter it carries, as
-- Parun.Types.CostComponent is.
data Sacrifice keyword = MkSacrifice
  { count :: ObjectCount.ObjectCount,
    whichPermanents :: Filter.Filter keyword,
    -- | What no two sacrificed permanents may share -- Transmutation Font's
    -- "three artifact tokens with different names" (CR 201.2b). A joint
    -- condition on the chosen set, which no per-candidate Filter can state.
    differentIn :: Set.Set DifferentIn.DifferentIn
  }
  deriving (Eq, Ord, Show)
