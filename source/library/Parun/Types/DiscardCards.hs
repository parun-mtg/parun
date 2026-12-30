{-# LANGUAGE Safe #-}

module Parun.Types.DiscardCards where

import qualified Data.Set as Set
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.Trait as Trait

-- | The payload of Parun.Types.CostComponent's DiscardCards arm: CR 601.2f's
-- discard as a cost, from the paying player's hand.
--
-- `count` is exact, unless it is ObjectCount.Every, which picks nothing and so
-- reads no `selection`.
--
-- `selection` is CR 701.9b's; a random one is paid in CR 601.2h's second pass
-- (Parun.Engine.Cost.paidInSecondPass).
--
-- A cost that names no quality is @And []@.
data DiscardCards keyword = MkDiscardCards
  { count :: ObjectCount.ObjectCount,
    whichCards :: Filter.Filter keyword,
    selection :: CardSelection.CardSelection,
    -- | What the cards discarded must hold in common, if anything, such as a name (CR 201.2a).
    sharing :: Maybe Trait.Trait,
    -- | What no two cards discarded may share, such as a name (CR 201.2b).
    differentIn :: Set.Set DifferentIn.DifferentIn
  }
  deriving (Eq, Ord, Show)
