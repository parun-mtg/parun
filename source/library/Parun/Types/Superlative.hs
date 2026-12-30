{-# LANGUAGE Safe #-}

module Parun.Types.Superlative where

import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.PlayerMeasure as PlayerMeasure
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | The players whose measure stands in @comparison@ to every other compared
-- player's: a tie names nobody under GreaterThan, and each tied player under
-- AtLeast.
data Superlative = MkSuperlative
  { measure :: PlayerMeasure.PlayerMeasure,
    comparison :: Comparison.Comparison,
    -- | Who is compared, against CR 109.5's "you"; AnyPlayer is the whole table.
    among :: PlayerRelation.PlayerRelation
  }
  deriving (Eq, Ord, Show)
