{-# LANGUAGE Safe #-}

module Parun.Types.ChosenCardInHand where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.OnePer as OnePer
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 402.3 with a choice: whose hand is looked in -- which is also who picks --
-- what may be picked, and HOW MANY.

-- The count is per hand, of distinct cards (CR 608.2c): "two cards from your
-- hand" is one instruction over two cards (CR 608.2f), not two choices that may
-- name the same card. CR 609.3 covers the shortfall.
data ChosenCardInHand = MkChosenCardInHand
  { player :: PlayerRef.PlayerRef,
    filter :: Filter.Filter Keyword.Keyword,
    count :: HowMany.HowMany,
    onePer :: Maybe OnePer.OnePer
  }
  deriving (Eq, Ord, Show)
