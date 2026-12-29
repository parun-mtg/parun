{-# LANGUAGE Safe #-}

module Parun.Types.DiscardCards where

import qualified Data.Set as Set
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.Trait as Trait

-- | The payload of Parun.Types.CostComponent's DiscardCards arm (#1620): CR
-- 601.2f's discard as a cost, discarding this many matching cards from the
-- paying player's hand.
--
-- count is exact, unless it is ObjectCount.Every, which picks nothing and so
-- reads no selection.
--
-- selection is CR 701.9b's: the payer chooses unless the cost says at random,
-- which CR 601.2h pays in its second pass (Parun.Engine.Cost.paidInSecondPass).
--
-- A cost that names no quality is @And []@ (Cathartic Reunion).
data DiscardCards keyword = MkDiscardCards
  { count :: ObjectCount.ObjectCount,
    whichCards :: Filter.Filter keyword,
    selection :: CardSelection.CardSelection,
    -- | What the cards discarded must hold in common, if anything -- Sphinx of
    -- the Chimes's "two nonland cards with the same name" (CR 201.2a).
    -- Parun.Types.TapPermanents' field, for its reason.
    sharing :: Maybe Trait.Trait,
    -- | What no two cards discarded may share -- Ormos, Archive Keeper's
    -- "three cards with different names" (CR 201.2b). Parun.Types.Sacrifice's
    -- field, for its reason.
    differentIn :: Set.Set DifferentIn.DifferentIn
  }
  deriving (Eq, Ord, Show)
