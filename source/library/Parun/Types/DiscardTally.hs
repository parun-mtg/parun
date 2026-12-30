{-# LANGUAGE Safe #-}

module Parun.Types.DiscardTally where

import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.WhichTurn as WhichTurn

-- | CR 701.9a / 608.2i: which of a player's discards Parun.Types.TurnTally's CardsDiscarded counts.
data DiscardTally = MkDiscardTally
  { -- | Which discards count, a trigger's DiscardWay (CR 702.29c's cycle).
    way :: DiscardWay.DiscardWay,
    -- | The card as it left the hand (CR 608.2i).
    filter :: Filter.Filter Keyword.Keyword,
    turn :: WhichTurn.WhichTurn
  }
  deriving (Eq, Ord, Show)
