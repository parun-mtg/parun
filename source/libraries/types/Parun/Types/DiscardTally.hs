{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.DiscardTally where

import qualified Data.Data as Data
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.WhichTurn as WhichTurn

-- | CR 701.9a / 608.2i: which of a player's discards Parun.Types.TurnTally's
-- CardsDiscarded counts -- Yidaro, Wandering Monster's "if you've cycled a card
-- named Yidaro, Wandering Monster four or more times this game".
--
-- `filter` shadows the Prelude's, for the reason Parun.Types.Count's does.
data DiscardTally = MkDiscardTally
  { -- | Which discards count, a trigger's DiscardWay (CR 702.29c's cycle).
    way :: DiscardWay.DiscardWay,
    -- | The card as it left the hand (CR 608.2i).
    filter :: Filter.Filter Keyword.Keyword,
    turn :: WhichTurn.WhichTurn
  }
  deriving (Data.Data, Eq, Ord, Show)
