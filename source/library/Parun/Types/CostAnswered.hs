{-# LANGUAGE Safe #-}

module Parun.Types.CostAnswered where

import qualified Parun.Types.CostAnswer as CostAnswer
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 118.1: an effect asked a cost of a player, who paid it or did not.
data CostAnswered = MkCostAnswered
  { payer :: PlayerId.PlayerId,
    -- | CR 109.5: who controls what asked: the spell or ability resolving, or the taxing effects.
    controller :: PlayerId.PlayerId,
    answer :: CostAnswer.CostAnswer
  }
  deriving (Eq, Ord, Show)
