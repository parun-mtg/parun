{-# LANGUAGE Safe #-}

module Parun.Types.CantBeBlockedBy where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.Quantity as Quantity

-- | CR 509.1b's PAIRWISE restriction: which attackers are restricted, which
-- blockers are barred from them, and that rule's "unless" gate.
data CantBeBlockedBy = MkCantBeBlockedBy
  { affected :: Affected.Affected,
    blockers :: Filter.Filter Keyword.Keyword,
    -- | CR 109.5: the object 'blockers' is read from. Counterpart unless written.
    frame :: PairwiseFrame.PairwiseFrame,
    -- | Nothing is the unconditional restriction.
    unless :: Maybe Condition.Condition,
    -- | CR 116.2d: the stating ability's name, by which a payment ignores it.
    name :: Maybe AbilityName.AbilityName,
    -- | CR 509.1b: what either side's EnclosingAmount compares to, read for the SOURCE (CR 109.5).
    amount :: Maybe Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
