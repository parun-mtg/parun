{-# LANGUAGE Safe #-}

module Parun.Types.PlayBudget where

import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayAllowance as PlayAllowance
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 601.3: how many more of the cards one Effect.GrantPlayFromExile covers
-- may be played under it. Each covered card's Parun.Types.ExilePlayPermission
-- holds the same value, and Parun.Engine.Cast.spendPlayBudget spends it across
-- all of them.
data PlayBudget = MkPlayBudget
  { -- | The plays left. Spending the last clears every permission sharing this budget.
    remaining :: PlayAllowance.PlayAllowance,
    -- | The objects the grant covered as it was granted; one since moved is not named (CR 400.7).
    covers :: Set.Set ObjectId.ObjectId,
    -- | When the grant was made, telling this budget from another grant's over the same cards.
    granted :: Timestamp.Timestamp
  }
  deriving (Eq, Ord, Show)
