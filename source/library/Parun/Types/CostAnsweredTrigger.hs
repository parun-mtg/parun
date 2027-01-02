{-# LANGUAGE Safe #-}

module Parun.Types.CostAnsweredTrigger where

import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | CR 603.2: "whenever [a player] pays a tax" or "doesn't pay the [cost]".
data CostAnsweredTrigger = MkCostAnsweredTrigger
  { payer :: PlayerRelation.PlayerRelation,
    -- | Who controls the spell, ability or effect that asked.
    controller :: PlayerRelation.PlayerRelation,
    -- | CR 118.12: the whole optional cost that went unpaid; Nothing for one paid with mana.
    declined :: Maybe ManaCost.ManaCost
  }
  deriving (Eq, Ord, Show)
