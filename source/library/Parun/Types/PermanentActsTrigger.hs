{-# LANGUAGE Safe #-}

module Parun.Types.PermanentActsTrigger where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | CR 603.2: which permanent's action fires the ability, what the card the act
-- revealed must be (Nicanzil, Current Conductor), who must have paid for it
-- (Hibernation's End), which exert paragraph it was made through (Glory-Bound
-- Initiate), and per permanent or per batch (CR 603.2c). An absent narrowing
-- asks nothing.
data PermanentActsTrigger = MkPermanentActsTrigger
  { acted :: PermanentActed.PermanentActed (Maybe (Filter.Filter Keyword.Keyword)) () (Maybe PlayerRelation.PlayerRelation) (Maybe AbilityName.AbilityName) ActingPermanent.ActingPermanent,
    batching :: Batching.Batching
  }
  deriving (Eq, Ord, Show)
