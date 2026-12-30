{-# LANGUAGE Safe #-}

module Parun.Types.CompanionCondition where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter

-- | CR 702.139a's [Condition], which the rule gives no fixed shape.
data CompanionCondition keyword
  = -- | CR 702.139a: every card in the starting deck matches the Filter.
    EachCard (Filter.Filter keyword)
  | -- | CR 702.139a / 100.2: at least this many cards more than the game's minimum deck size.
    CardsOverMinimum Natural.Natural
  | -- | CR 702.139a / 201.2b: the deck's cards matching the Filter have different names.
    DifferentNames (Filter.Filter keyword)
  | -- | CR 702.139a / 205.2a: one card type is shared by every card matching the Filter.
    SharedCardType (Filter.Filter keyword)
  deriving (Eq, Ord, Show)
